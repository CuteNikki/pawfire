extends "res://tests/checks.gd"
# What time it is where the player is, all around the world. Browsers go the same way in Godot as Linux does. A program stays in the time
# zone it began in, so this starts itself once more in each of them.

const IN_IT := "--in="
const PLACES: Array[String] = [
	"America/St_Johns", "Pacific/Marquesas", "Asia/Kolkata", "Australia/Eucla", "Pacific/Chatham", "Pacific/Kiritimati", "America/New_York",
	"Europe/Berlin", "Australia/Sydney",
]

func run() -> void:
	for one in OS.get_cmdline_user_args(): if one.begins_with(IN_IT): return at(one.trim_prefix(IN_IT))
	for place in PLACES:
		OS.set_environment("TZ", place)
		var said := []
		var ending := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", get_script().resource_path, "--", IN_IT + place], said, true)
		is_equal(ending, 0, "in %s: %s" % [place, "".join(said).right(700)])

func at(place: String) -> void:
	var moment := CampTime.calendar()
	var offset := Zones.offset_at(place, moment)
	is_equal(CampTime.offset(), offset, "minutes ahead of UTC")
	is_equal(CampTime.local_date(moment), Time.get_datetime_dict_from_unix_time(floori(moment / 1000) + offset * 60), "the calendar")
	is_equal(Zones.offset_at(DeviceZone.by_offset(), moment), offset, "a zone with the same time")
