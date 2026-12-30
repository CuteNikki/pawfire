class_name WholeFile
# Writes a file that's either all new then or still what it was: the disk may be full, or the program may end in the middle of it.
#
#   if not WholeFile.write("user://settings.json", text.to_utf8_buffer()): ...

# What it's called until it's complete
const NEW := ".new"

# Whether it worked. With `permissions`, only those they are for can read it, where a system has that.
static func write(path: String, bytes: PackedByteArray, permissions := 0) -> bool:
	var file := FileAccess.open(path + NEW, FileAccess.WRITE)
	if not file: return false
	if permissions: FileAccess.set_unix_permissions(path + NEW, permissions)
	file.store_buffer(bytes)
	file.close()
	# On a full disk some of it may only fail when it's closed, which says nothing
	if FileAccess.get_size(path + NEW) == bytes.size() and DirAccess.rename_absolute(path + NEW, path) == OK: return true
	DirAccess.remove_absolute(path + NEW)
	return false
