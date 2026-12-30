@abstract
extends SceneTree
# What the tests of the rules and the connection are built on. Each has `run`, and ends with exit code 0, or 1 if a check failed.
# Those about the rules that the server has, too, read its values from build/compare, which `bun tools/compare/all.ts` writes.

# No more than this many of the same kind are printed
const SHOWN := 12

var passed := 0
var failed := 0
var errors := Errors.new()

# A mistake in a script ends whatever it's in without another word, so all after it would look right. Something of another kind in a
# list or a dictionary that only takes one is Godot's error rather than the script's, and it goes on.
class Errors extends Logger:
	var count := 0
	func _log_error(_function: String, file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT or file.ends_with("container_type_validate.cpp"): count += 1

func _initialize() -> void:
	OS.add_logger(errors)
	await process_frame
	@warning_ignore("redundant_await")
	await run()
	OS.remove_logger(errors)
	if errors.count > 0 or passed + failed == 0: is_true(false, "%d mistakes in scripts, see above" % errors.count)
	print("%s: %d right, %d wrong" % [get_script().resource_path.get_file(), passed, failed])
	quit(1 if failed else 0)

@abstract func run() -> void

func is_true(value: bool, what: String) -> void:
	if value:
		passed += 1
		return
	failed += 1
	if failed <= SHOWN: printerr("  wrong: ", what)

# Also the same if one has whole numbers and the other floats
func is_equal(got: Variant, wanted: Variant, what: String) -> void:
	is_true(Checked.is_same_all(got, wanted), "%s: got %s, wanted %s" % [what, str(got).left(400), str(wanted).left(400)])

func is_near(got: float, wanted: float, what: String, off := 1e-12) -> void:
	is_true(absf(got - wanted) <= off, "%s: got %s, wanted %s" % [what, got, wanted])

# What the server's rules say, written by the script with the same name in tools/compare
func expected(name: String) -> Variant:
	var path := "res://build/compare/%s.json" % name
	if not FileAccess.file_exists(path):
		printerr("Run `bun tools/compare/all.ts` first, %s is missing" % path)
		quit(1)
	return JSON.parse_string(FileAccess.get_file_as_string(path))

# What the first Pawfire said, which was a website and isn't there anymore to ask
func kept(name: String) -> Variant: return JSON.parse_string(FileAccess.get_file_as_string("res://tests/expected/%s.json" % name))

# The scripts in a folder with these words in them, for what only one place may do
static func scripts_with(words: String, folder: String) -> Array[String]:
	var found: Array[String] = []
	for name in DirAccess.get_files_at(folder): if name.ends_with(".gd") and words in FileAccess.get_file_as_string(folder.path_join(name)): found.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder): found.append_array(scripts_with(words, folder.path_join(name)))
	return found
