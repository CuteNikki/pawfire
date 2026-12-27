class_name DeviceZone
# The time zone that this device is in, by its name, such as Europe/Berlin. Godot only knows how far off it is.

const LINK := "/etc/localtime"
const FOLDER := "zoneinfo/"
const UTC := "UTC"
# How Windows calls the most common ones, by the beginning of it, as it has names of its own
const ON_WINDOWS := {
	"W. Europe": "Europe/Berlin", "Romance": "Europe/Paris", "Central Europe": "Europe/Budapest", "Central European": "Europe/Warsaw",
	"GMT": "Europe/London", "Greenwich": "Atlantic/Reykjavik", "E. Europe": "Europe/Chisinau", "FLE": "Europe/Kiev", "GTB": "Europe/Bucharest",
	"Turkey": "Europe/Istanbul", "Russian": "Europe/Moscow", "Israel": "Asia/Jerusalem", "Egypt": "Africa/Cairo", "South Africa": "Africa/Johannesburg",
	"Arabian": "Asia/Dubai", "Arab ": "Asia/Riyadh", "Iran": "Asia/Tehran", "India": "Asia/Kolkata", "SE Asia": "Asia/Bangkok",
	"Singapore": "Asia/Singapore", "China": "Asia/Shanghai", "Taipei": "Asia/Taipei", "Tokyo": "Asia/Tokyo", "Korea": "Asia/Seoul",
	"AUS Eastern": "Australia/Sydney", "E. Australia": "Australia/Brisbane", "Cen. Australia": "Australia/Adelaide", "W. Australia": "Australia/Perth",
	"New Zealand": "Pacific/Auckland", "Hawaiian": "Pacific/Honolulu", "Alaskan": "America/Anchorage", "Pacific": "America/Los_Angeles",
	"US Mountain": "America/Phoenix", "Mountain": "America/Denver", "Central America": "America/Guatemala", "Central": "America/Chicago",
	"US Eastern": "America/Indianapolis", "Eastern": "America/New_York", "Atlantic": "America/Halifax", "Newfoundland": "America/St_Johns",
	"E. South America": "America/Sao_Paulo", "Argentina": "America/Buenos_Aires", "SA Pacific": "America/Bogota",
}

static func find() -> String:
	var zone := ""
	if OS.has_feature("web"): zone = JavaScriptBridge.get_interface("Intl").DateTimeFormat().resolvedOptions().timeZone
	elif OS.has_environment("TZ"): zone = OS.get_environment("TZ").trim_prefix(":")
	elif OS.has_feature("windows"): zone = on_windows(Time.get_time_zone_from_system().name)
	else:
		var etc := DirAccess.open(LINK.get_base_dir())
		var leads := etc.read_link(LINK) if etc and etc.is_link(LINK) else ""
		zone = leads.substr(leads.find(FOLDER) + FOLDER.length()) if FOLDER in leads else ""
	return zone if Zones.has(zone) else by_offset()

static func on_windows(called: String) -> String:
	var found := ""
	var longest := 0
	for beginning: String in ON_WINDOWS:
		if not called.begins_with(beginning) or beginning.length() <= longest: continue
		found = ON_WINDOWS[beginning]
		longest = beginning.length()
	return found

# One where it's the same time right now, which is right until the clocks change
static func by_offset() -> String:
	var bias: int = Time.get_time_zone_from_system().bias
	if bias == 0: return UTC
	for place: Array in Zones.PLACES: if Zones.offset_at(place[1], CampTime.calendar()) == bias: return place[1]
	return UTC
