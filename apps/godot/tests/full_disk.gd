extends "res://tests/checks.gd"
# What was saved stays when the disk is full, also if the new one doesn't fit anymore. On Linux, this starts itself once more on a small disk
# in memory, which only that one sees.

const ON_IT := "--full"
const DISK := "user://full-disk"
# Where the disk is, and then which Godot, project and test. Godot has a shell read all of it before, so there's nothing in it for that one.
const START := "mount -t tmpfs -o size=1m none '%s' && XDG_DATA_HOME='%s' exec '%s' --headless --path '%s' --script '%s' -- " + ON_IT
# More than what's freed when a small file is emptied
const LONG := 9000

func run() -> void:
	if ON_IT in OS.get_cmdline_user_args():
		await _fill_it()
		return
	_writes()
	_finds_new()
	await _leaves_theirs()
	var disk := ProjectSettings.globalize_path(DISK)
	DirAccess.make_dir_recursive_absolute(disk)
	if OS.execute("unshare", ["-rm", "true"]) != 0: print("No small disk here, so nothing was tried with a full one")
	else:
		var said := []
		var ending := OS.execute("unshare", ["-rm", "sh", "-c", START % [disk, disk, OS.get_executable_path(), ProjectSettings.globalize_path("res://"), get_script().resource_path]], said, true)
		is_equal(ending, 0, "on a full disk: " + "".join(said).right(1500))
	DirAccess.remove_absolute(disk)

func _text(path: String) -> String: return FileAccess.get_file_as_string(path)

func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _writes() -> void:
	var path := "user://whole-file"
	is_true(WholeFile.write(path, "one".to_utf8_buffer()) and WholeFile.write(path, "two".to_utf8_buffer()), "a new one, and one in place of it")
	is_equal(_text(path), "two", "that's in it")
	is_equal(FileAccess.file_exists(path + WholeFile.NEW), false, "with nothing next to it")
	DirAccess.make_dir_absolute(path + WholeFile.NEW)
	is_equal([WholeFile.write(path, "three".to_utf8_buffer()), _text(path)], [false, "two"], "no place for the new one")
	DirAccess.remove_absolute(path + WholeFile.NEW)
	WholeFile.erase(path)

# On Windows, the old file goes before the new one takes its place, so that one can be all there is
func _finds_new() -> void:
	var path := "user://whole-file"
	var new := path + WholeFile.NEW
	# Nothing can be moved to where a folder is
	DirAccess.make_dir_absolute(path)
	is_equal([WholeFile.write(path, "one".to_utf8_buffer()), _text(new)], [false, "one"], "the new one stays if it can't be moved and there's no other")
	is_equal(WholeFile.read_text(path), "one", "it's read from there")
	is_equal([WholeFile.write(path, "two".to_utf8_buffer()), _text(new)], [false, "one"], "and nothing is written over it")
	DirAccess.remove_absolute(path)
	is_equal([WholeFile.read_text(path), _text(path), FileAccess.file_exists(new)], ["one", "one", false], "once it can be moved, it is")
	DirAccess.rename_absolute(path, new)
	is_equal([WholeFile.write(path, "three".to_utf8_buffer()), _text(path)], [true, "three"], "writing goes on from there, too")
	_put(new, "left behind")
	is_equal(WholeFile.read_text(path), "three", "what's next to a file that's there doesn't count")
	WholeFile.erase(path)
	is_equal(WholeFile.read_text(path), "", "and doesn't come back when that one goes")

	var folder := "user://test-only-new"
	DirAccess.make_dir_absolute(folder)
	var storage := Storage.new(folder)
	_put(storage.path_of(Storage.GUEST) + WholeFile.NEW, JSON.stringify({ name = "Hazel" }))
	is_equal(storage.read(Storage.GUEST), { name = "Hazel" }, "who they are")
	_put(storage.path_of(Storage.ACCOUNT) + WholeFile.NEW, "{}")
	storage.erase(Storage.ACCOUNT)
	is_equal(storage.read(Storage.ACCOUNT), null, "nobody comes back who has signed out")
	storage.erase(Storage.GUEST)
	DirAccess.remove_absolute(folder)

	for file: String in [Settings.FILE, Learned.FILE, BenchmarkRun.TRAIL]: WholeFile.erase(file)
	_put(Settings.FILE + WholeFile.NEW, JSON.stringify({ microphone_id = "mine" }))
	is_equal(Settings.new().values[&"microphone_id"], "mine", "settings")
	WholeFile.erase(Settings.FILE)
	_put(Learned.FILE + WholeFile.NEW, JSON.stringify({ walk = Learned.ENOUGH }))
	Learned.forget_all()
	is_equal(Learned.knows(&"walk"), true, "which hints are known")
	WholeFile.erase(Learned.FILE)
	Learned.forget_all()
	var trail := FileAccess.open(BenchmarkRun.TRAIL + WholeFile.NEW, FileAccess.WRITE)
	trail.store_buffer(var_to_bytes({ scenes = [], stopped = {} }))
	trail.close()
	is_equal(BenchmarkRun.take_trail().has("scenes"), true, "what a benchmark got to")
	is_equal(BenchmarkRun.take_trail(), {}, "only once")

# Someone's own file that's called as the new one would be
func _leaves_theirs() -> void:
	var folder := "user://test-theirs"
	DirAccess.make_dir_absolute(folder)
	_put(folder.path_join("report.txt.new"), "theirs")
	var path := await SavedFile.save("ours".to_utf8_buffer(), "report.txt", "text/plain", folder)
	is_equal([_text(path), _text(folder.path_join("report.txt.new"))], ["ours", "theirs"], "a file of the player next to it")
	is_equal(DirAccess.get_files_at(folder).size(), 2, "and nothing else is there")
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

func _fill_it() -> void:
	var long := "x".repeat(LONG)
	var storage := Storage.new()
	storage.write(Storage.GUEST, { name = "Hazel" })
	storage.write(Storage.COUNTER, { counter = "0" })
	Settings.change({ &"microphone_id": "mine" })
	Settings.keep_now()
	Learned.master(&"walk")
	var photo := await SavedFile.save("small".to_utf8_buffer(), "report.txt", "text/plain", OS.get_user_data_dir())
	var filler := FileAccess.open("user://filler", FileAccess.WRITE)
	while DirAccess.open("user://").get_space_left() > 0:
		filler.store_buffer("x".repeat(4096).to_utf8_buffer())
		filler.flush()

	storage.write(Storage.GUEST, { name = "Clover" })
	is_equal(storage.read(Storage.GUEST), { name = "Clover" }, "it goes on with the new name while it's open")
	is_equal(Storage.new().read(Storage.GUEST), { name = "Hazel" }, "and has the last one it could save the next time")
	Settings.change({ &"microphone_id": long })
	Settings.keep_now()
	is_equal(Settings.read(JSON.parse_string(_text(Settings.FILE)))[&"microphone_id"], "mine", "settings")
	Learned.master(StringName(long))
	Learned.forget_all()
	is_equal([Learned.knows(&"walk"), Learned.knows(StringName(long))], [true, false], "which hints are known")
	is_equal([WholeFile.write(photo, long.to_utf8_buffer()), _text(photo)], [false, "small"], "a file that would have been replaced")
	is_equal(await SavedFile.save(long.to_utf8_buffer(), "other.txt", "text/plain", OS.get_user_data_dir()), "", "the player hears that a file wasn't saved")
	is_equal(FileAccess.file_exists("user://other.txt"), false, "and no half of it is there")

	filler.close()
	DirAccess.remove_absolute("user://filler")
	storage.write(Storage.GUEST, { name = "Biscuit" })
	is_equal([storage.read(Storage.GUEST), Storage.new().read(Storage.GUEST)], [{ name = "Biscuit" }, { name = "Biscuit" }], "with room again, it's saved as always")
