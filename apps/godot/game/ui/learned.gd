class_name Learned
# What the player has done or been shown how often, on this device, for hints to go away once they are known
#
#   Learned.begin(is_new)         # once, before any hint: whether somebody plays here for the first time ever
#   Learned.note(&"cast")         # once more
#   Learned.master(&"walk")       # they know it, from now on
#   Learned.knows(&"walk")        # whether nobody has to say so anymore

const FILE := "user://learned.json"
# What was there before that, for whoever had thrown a snowball
const THREW := "user://threw-snowball"
# After so many times, they know
const ENOUGH := 3
const NEW := "new"

static var _times: Dictionary = {}
static var _is_read := false

static func begin(is_new: bool) -> void:
	_read()
	# Whoever left in the middle of their first minutes goes on with them
	if not _times.has(NEW): _keep(NEW, int(is_new))

static func is_new() -> bool:
	_read()
	return _times.get(NEW, 0) > 0

static func knows(what: StringName) -> bool:
	_read()
	return _times.get(String(what), 0) >= ENOUGH

static func note(what: StringName) -> void: if not knows(what): _keep(what, _times.get(String(what), 0) + 1)
static func master(what: StringName) -> void: if not knows(what): _keep(what, ENOUGH)

static func forget_all() -> void:
	_times = {}
	_is_read = false

static func _keep(what: String, times: int) -> void:
	_times[what] = times
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(_times))

static func _read() -> void:
	if _is_read: return
	_is_read = true
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary: for what: Variant in saved: if saved[what] is float: _times[str(what)] = int(saved[what])
	if FileAccess.file_exists(THREW) or OldSettings.has_thrown(): _times["throw"] = ENOUGH
