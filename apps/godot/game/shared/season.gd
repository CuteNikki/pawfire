class_name Season
# packages/shared/src/sky/season.ts. A season is its name, such as "spring". The season at a camp is a dictionary, as the server
# sends it: { season, moves: whether another one comes after it, days: how many of the camp's days it has, or null to follow
# the calendar }.

# The four that nature knows
const NATURES: Array[String] = ["spring", "summer", "fall", "winter"]
# Times of the year with decorations, in the order they come in, and what nature is like meanwhile
const HOLIDAYS := {
	valentines = "spring",
	easter = "spring",
	pride = "summer",
	halloween = "fall",
	christmas = "winter",
	newyear = "winter",
}
# What time of the year it can be at a camp
const SEASONS: Array[String] = ["spring", "summer", "fall", "winter", "valentines", "easter", "pride", "halloween", "christmas", "newyear"]

const DAY := 24 * 60 * 60

static func is_season(value: Variant) -> bool: return value is String and value in SEASONS

static func nature_of(season: String) -> String: return HOLIDAYS.get(season, season)

static func season_after(season: String) -> String: return NATURES[(NATURES.find(nature_of(season)) + 1) % NATURES.size()]

@warning_ignore("integer_division")
static func unix_day(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({ year = year, month = month, day = day, hour = 0, minute = 0, second = 0 }) / DAY

# Easter Sunday of a year, by the usual way of working it out for the Gregorian calendar
@warning_ignore("integer_division")
static func easter_sunday(year: int) -> int:
	var a := year % 19
	var b := year / 100
	var c := year % 100
	var g := (b - (b + 8) / 25 + 1) / 3
	var h := (19 * a + b - b / 4 - g + 15) % 30
	var l := (32 + 2 * (b % 4) + 2 * (c / 4) - h - (c % 4)) % 7
	var m := (a + 11 * h + 22 * l) / 451
	var days := h + l - 7 * m + 114
	return unix_day(year, days / 31, days % 31 + 1)

# What is celebrated on a day of the year, or nothing
static func holiday_on(year: int, month: int, day: int) -> String:
	if month == 2 and day >= 13 and day <= 15: return "valentines"
	# From Palm Sunday to Easter Monday
	var since := unix_day(year, month, day) - easter_sunday(year)
	if since >= -7 and since <= 1: return "easter"
	if month == 6: return "pride"
	if month == 10: return "halloween"
	if (month == 12 and day == 31) or (month == 1 and day == 1): return "newyear"
	# Until Epiphany
	if month == 12 or (month == 1 and day <= 6): return "christmas"
	return ""

# The season on a day of the real year. Each lasts three months, and winter begins in December.
@warning_ignore("integer_division")
static func season_on(year: int, month: int, day: int) -> String:
	var holiday := holiday_on(year, month, day)
	return holiday if holiday else NATURES[(month + 9) % 12 / 3]

# The one there is where the player is, or was at another moment, in ms since 1970
static func season_now(today := CampTime.calendar()) -> String:
	var date := CampTime.local_date(today)
	return season_on(date.year, date.month, date.day)
