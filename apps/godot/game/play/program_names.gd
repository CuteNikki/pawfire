class_name ProgramNames
# What other programs on this computer are called, for telling someone which of them to close. Only on Linux.

# What Windows programs run in. Which one it is comes after that.
const RUNNERS := "wine"
# Ids of programs shorter than this may be a part of anything
const ID_LEAST := 4
const FOLDERS := "/usr/local/share:/usr/share"
const FLATPAKS := "/var/lib/flatpak/exports/share"
const DELETED := " (deleted)"
const LONGEST := 4096

# { file: name } of those that were asked for already, and all that are installed: { id, command, name }
static var _found := {}
static var _installed: Array[Dictionary] = []

# Where the file of a running program is, or at least what it's called. "" if it's gone.
static func file_of(pid: int) -> String:
	# Those of someone else don't tell
	var file := DirAccess.open("/").read_link("/proc/%d/exe" % pid).trim_suffix(DELETED)
	if file and not file.get_file().begins_with(RUNNERS): return file
	var said := FileAccess.open("/proc/%d/cmdline" % pid, FileAccess.READ)
	var bytes := said.get_buffer(LONGEST) if said else PackedByteArray()
	# The words of it have zeros between them
	var end := bytes.find(0)
	var command := (bytes.slice(0, end) if end >= 0 else bytes).get_string_from_utf8().replace("\\", "/")
	return command if command else file

# What people know it as if it's one of the installed programs, or else the name of its file
static func name_of(file: String) -> String:
	if not _found.has(file):
		if not _installed: _installed = _read_all()
		_found[file] = find(file, _installed)
	return _found[file]

static func find(file: String, installed: Array[Dictionary]) -> String:
	var command := file.get_file().to_lower()
	var same := installed.filter(func(one: Dictionary) -> bool: return one.command == command)
	# Others may start it for something else, such as one game of a store
	for one: Dictionary in same: if one.id == command: return one.name
	if same: return same[0].name
	# Some are started by a script with another name, but their folder tells
	var folders := "-%s-" % file.to_lower().trim_prefix("/").replace("/", "-")
	for one in installed: if one.id.length() >= ID_LEAST and "-%s-" % one.id in folders: return one.name
	return file.get_file()

# { id, command, name } from the lines of what a program was installed with, or an empty one
static func read(id: String, lines: PackedStringArray) -> Dictionary:
	var about := {}
	for line in lines:
		# After the program itself come other things it can do
		if line.begins_with("[") and about: break
		var key := line.get_slice("=", 0)
		# Not one that anyone sees, but something for other programs
		if line == "NoDisplay=true": return {}
		if key in ["Name", "Exec"] and not about.has(key): about[key] = line.trim_prefix(key + "=").strip_edges()
	if about.size() < 2: return {}
	var words: PackedStringArray = about.Exec.replace("\"", "").split(" ", false)
	return { id = id.to_lower(), command = words[0].get_file().to_lower(), name = about.Name } if words else {}

static func _read_all() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var own := OS.get_environment("XDG_DATA_HOME")
	var shared := OS.get_environment("XDG_DATA_DIRS")
	var folders := PackedStringArray([own if own else OS.get_environment("HOME").path_join(".local/share")])
	folders.append_array((shared if shared else FOLDERS).split(":", false))
	if not FLATPAKS in folders: folders.append(FLATPAKS)
	for folder in folders:
		var place := folder.path_join("applications")
		if not DirAccess.dir_exists_absolute(place): continue
		for file in DirAccess.get_files_at(place):
			if file.get_extension() != "desktop": continue
			var one := read(file.get_basename(), FileAccess.get_file_as_string(place.path_join(file)).split("\n"))
			if one: all.append(one)
	return all
