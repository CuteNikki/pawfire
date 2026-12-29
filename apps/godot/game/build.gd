class_name Build
# Which build of the game this is. The number goes up with every change, so a higher one is a newer one. Whoever tells about something
# that went wrong, or how fast it ran, can say which one that was, as browsers may still have an older one.

# Written by addons/build-time, one after the other: the number, the change it was made from, and when in UTC
const FILE := "res://build.txt"

# { number, change, at }, or empty if it wasn't exported
static func read() -> Dictionary: return parse(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else {}

static func parse(written: String) -> Dictionary:
	var parts := written.strip_edges().split(" ", true, 2)
	return { number = parts[0], change = parts[1], at = parts[2] } if parts.size() == 3 else {}

# For players
static func title(about := read()) -> String: return "Build %s" % about.number if about else "Not exported"
# For whoever looks into it
static func text(about := read()) -> String: return "Build %s (%s), made %s UTC" % [about.number, about.change, about.at] if about else "Not exported"
