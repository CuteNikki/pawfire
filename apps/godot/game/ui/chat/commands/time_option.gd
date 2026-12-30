class_name TimeOption
extends CommandOption
# A time for the camp: a word for one, as on a clock, such as 18 or 18:30, or a big city whose real time it follows. Its value is a change
# of CampTime.

const MINUTES := 60

# What can be said instead of an hour. `here` is the time zone of the player.
static var times := {
	sunrise = { change = { hour = 6 }, about = "6:00" },
	day = { change = { hour = 12 }, about = "12:00" },
	sunset = { change = { hour = 19.5 }, about = "19:30" },
	night = { change = { hour = 23 }, about = "23:00" },
	here = { change = { zone = DeviceZone.find() }, about = "Your own time zone, for everyone" },
	stop = { change = { moves = false }, about = "It stays what it is" },
	go = { change = { moves = true }, about = "It goes on" },
}
static var clock := RegEx.create_from_string("^(\\d{1,2})(?::(\\d{2}))?$")

func _init(more := {}) -> void:
	hint = "A time such as 18:30, or a big city"
	super(&"change", more)

func read(typed: String, asked: Dictionary, _who: Dictionary) -> Dictionary:
	var word := typed.strip_edges().to_lower()
	if times.has(word): return { value = times[word].change, rest = "" }
	for place: Array in Zones.PLACES: if place[0].to_lower() == word: return { value = { zone = place[1] }, rest = "" }
	var found := clock.search(word)
	if found and int(found.get_string(1)) < CampTime.HOURS and int(found.get_string(2)) < MINUTES:
		return { value = { hour = int(found.get_string(1)) + int(found.get_string(2)) / float(MINUTES) }, rest = "" }
	return { error = "Try %s with one of these: %s, a time such as 18:30, or a big city" % [asked.command.path, one_of_these(times.keys())] }

func suggest(part: String, _asked: Dictionary, _who: Dictionary) -> Array[Dictionary]:
	var found := from(words(), part)
	# There are too many of them to show before anything of it is typed
	if part: for place: Array in Zones.PLACES: if place[0].to_lower().begins_with(part.to_lower()): found.append({ word = place[0], about = CampTime.clock_time(CampTime.hour_in(place[1])) + " right now" })
	return found

func words() -> Dictionary:
	var all := {}
	for word: String in times: all[word] = times[word].about
	return all
