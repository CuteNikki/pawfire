class_name CampTime
# packages/shared/src/sky/time.ts. The time at a camp is a dictionary, as the server sends it:
#   hour: hours since the midnight before the camp opened, at the moment `since`
#   since: on the server's clock, in ms
#   moves: whether it goes on from there, or stays what it is
#   length: how long a day and a night take together, in ms, unless it has a `zone`
#   zone: the time zone it follows, such as Europe/Berlin, or null for a time of its own
#   seed: any number, for each camp to get its own special nights
# A change of it has any of hour, moves, length, zone and aurora. What's missing stays as it is.
# Moments on the calendar are in ms since 1970.

# How long a day and a night take together in the beginning, in ms
const DAY_LENGTH := 20 * 60000.0
const HOURS := 24.0
const REAL_DAY := 24 * 60 * 60000.0
const NOON := HOURS / 2
# What time it is when a camp opens
const MORNING := 9.0
# How many of all nights have an aurora
const AURORAS := 1.0 / 6
# The most a camp's clock may be off from the real one, in hours
const OFF := 1.0 / 60

# The calendar's clock
static func calendar() -> float: return Time.get_unix_time_from_system() * 1000

# How many minutes the player's clock is ahead of UTC right now. Godot's own `bias` is an hour off where it's behind by half an hour, as
# in Newfoundland, on Linux and in browsers, but what the clock says is right everywhere.
static func offset() -> int:
	return roundi((Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system()) - Time.get_unix_time_from_system()) / 60)

# What the calendar says where the player is
static func local_date(moment := calendar()) -> Dictionary: return Time.get_datetime_dict_from_unix_time(floori(moment / 1000) + offset() * 60)

# Any number of hours as a time of day
static func as_hour(hours: float) -> float: return fmod(fmod(hours, HOURS) + HOURS, HOURS)

# How long a day takes at the camp, in ms
static func day_length(time: Dictionary) -> float: return time.length if time.zone == null else REAL_DAY

static func hours_at(time: Dictionary, now: float) -> float:
	return time.hour + ((now - time.since) / day_length(time) * HOURS if time.moves else 0.0)

# What time it really is somewhere, in hours
static func hour_in(zone: String, moment := calendar()) -> float:
	var clock := Time.get_time_dict_from_unix_time(floori(moment / 1000) + Zones.offset_at(zone, moment) * 60)
	return clock.hour + clock.minute / 60.0 + clock.second / 3600.0

static func is_zone(value: Variant) -> bool: return value is String and Zones.has(value)

# The place a time zone is named after
static func place_of(zone: String) -> String: return zone.get_slice("/", zone.get_slice_count("/") - 1).replace("_", " ")

# How many days have passed since the midnight before the camp opened
static func days_at(time: Dictionary, now: float) -> float: return hours_at(time, now) / HOURS

# What time of day it is when the server's clock says `now`
static func hour_at(time: Dictionary, now: float) -> float: return as_hour(hours_at(time, now))

# Counts the nights. A new one comes up at noon, when nobody sees it.
static func night_of(hours: float) -> int: return floori((hours - NOON) / HOURS)

static func is_aurora_night(seed_number: int, night: int) -> bool: return PawRandom.new(seed_number + night).next() < AURORAS

# Whether tonight is one of the rare nights with an aurora
static func has_aurora(time: Dictionary, now: float) -> bool: return is_aurora_night(int(time.seed), night_of(hours_at(time, now)))

# `today` is the real moment, for a time zone
static func change_time(time: Dictionary, change: Dictionary, now: float, today := calendar()) -> Dictionary:
	var zone: Variant = change.get("zone")
	var moves: Variant = change.get("moves")
	var length: Variant = change.get("length")
	var hour: Variant = hour_in(zone, today) if zone else change.get("hour")
	var hours := hours_at(time, now)
	var night := night_of(hours)
	if change.get("aurora"):
		while not is_aurora_night(int(time.seed), night): night += 1
	var time_of_day := as_hour((hours if hour == null else float(hour)) - NOON)
	var stops: bool = moves is bool and not moves
	return time.merged({
		# Otherwise always within the same night, or setting it over and over would bring up an aurora
		hour = night * HOURS + NOON + time_of_day,
		since = now,
		moves = moves if moves != null else (true if zone else time.moves),
		length = length if length != null else time.length,
		zone = zone if zone else (time.zone if hour == null and length == null and not stops else null),
	}, true)

# Puts the clock right if it's off from the one in its zone, such as when they change it for summer
static func correct_time(time: Dictionary, now: float, today: float) -> Dictionary:
	if time.zone == null: return time
	var off := as_hour(hour_in(time.zone, today) - hour_at(time, now) + NOON) - NOON
	return time if absf(off) < OFF else time.merged({ hour = hours_at(time, now) + off, since = now }, true)

# As on a clock, such as 18:05
@warning_ignore("integer_division")
static func clock_time(hour: float) -> String:
	var minutes := floori(as_hour(hour) * 60)
	return "%d:%02d" % [minutes / 60, minutes % 60]
