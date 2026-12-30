class_name WholeFile
# Files that are either all new after writing or still what they were: the disk may be full, or the program may end in the middle of it.
#
#   if not WholeFile.write("user://settings.json", text.to_utf8_buffer()): ...
#   var text := WholeFile.read_text("user://settings.json")     # "" if there's none
#   WholeFile.erase("user://settings.json")

# What it's called until it's complete
const NEW := ".new"

# Whether it worked. With `permissions`, only those they are for can read it, where a system has that. `new` is for folders where someone
# else may have a file that's called like that.
static func write(path: String, bytes: PackedByteArray, permissions := 0, new := path + NEW) -> bool:
	# It would be written over the only one there is
	if not _is_settled(path, new): return false
	var file := FileAccess.open(new, FileAccess.WRITE)
	if not file: return false
	if permissions: FileAccess.set_unix_permissions(new, permissions)
	file.store_buffer(bytes)
	file.close()
	# On a full disk some of it may only fail when it's closed, which says nothing
	var is_whole := FileAccess.get_size(new) == bytes.size()
	if is_whole and DirAccess.rename_absolute(new, path) == OK: return true
	# On Windows, Godot deletes the old one before it moves the new one. If that didn't work, this is all there is.
	if not is_whole or FileAccess.file_exists(path): DirAccess.remove_absolute(new)
	return false

# Empty if there's none
static func read(path: String) -> PackedByteArray:
	var there := path if _is_settled(path, path + NEW) else path + NEW
	return FileAccess.get_file_as_bytes(there) if FileAccess.file_exists(there) else PackedByteArray()

static func read_text(path: String) -> String: return read(path).get_string_from_utf8()

static func erase(path: String) -> void: for one: String in [path, path + NEW]: if FileAccess.file_exists(one): DirAccess.remove_absolute(one)

# Whether no new one is left without the old one. If there is, it only has to be moved to where it should have gone.
static func _is_settled(path: String, new: String) -> bool:
	return FileAccess.file_exists(path) or not FileAccess.file_exists(new) or DirAccess.rename_absolute(new, path) == OK
