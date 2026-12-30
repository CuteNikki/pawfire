class_name SavedFile
# Saves something as a file. Players choose where in the window that their system has for that, and without one it goes to their downloads.
# Browsers ask or don't, as they are set up.
#
#   var where := await SavedFile.save(bytes, "pawfire-data.json", "application/json")

# What it returns when they closed that window again
const CANCELED := "canceled"
# Nobody needs two of them at once
static var _is_asking := false

# Where it is now, "" when it didn't work, or CANCELED. With a folder it goes there without asking.
static func save(bytes: PackedByteArray, name: String, type: String, folder := "") -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(bytes, name, type)
		return name
	var path := _free_in(folder if folder else OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), name)
	if not folder and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		if _is_asking: return CANCELED
		_is_asking = true
		path = await _ask(path)
		_is_asking = false
		if path == CANCELED: return path
	# In a folder of the player, so it's called like nothing else there
	return path if WholeFile.write(path, bytes, 0, _free_in(path.get_base_dir(), path.get_file() + WholeFile.NEW)) else ""

# Shows the window with this in it, and returns what they made of it
static func _ask(path: String) -> String:
	var answers: Array[String] = []
	var filter := "*.%s" % path.get_extension()
	var on_answer := func(is_picked: bool, paths: PackedStringArray, _filter: int) -> void: answers.append(paths[0] if is_picked and paths else CANCELED)
	if DisplayServer.file_dialog_show("Save as", path.get_base_dir(), path.get_file(), false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, [filter], on_answer) != OK: return path
	while not answers: await (Engine.get_main_loop() as SceneTree).process_frame
	return answers[0]

# Never in place of what's there already: with a number behind its name then
static func _free_in(folder: String, name: String) -> String:
	var path := folder.path_join(name)
	var number := 1
	while FileAccess.file_exists(path):
		number += 1
		path = folder.path_join("%s-%d.%s" % [name.get_basename(), number, name.get_extension()])
	return path
