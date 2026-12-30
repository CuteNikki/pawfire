extends "res://tests/checks.gd"
# Which arguments Steam's version takes, as a friend's invitation can have any in it, and that nothing else in the game reads them

const OWN := "/home/ada/.local/share/pawfire"
const TAKES: Array[String] = ["--camp=BCDFGH", "--camp=everyone", "--server=http://127.0.0.1:4000", "--server=http://localhost:3002", "--server=http://localhost"]
const LEAVES: Array[String] = [
	"--pack=/tmp/evil.pck", "--settings={}", "--scene=res://tests/scenes/ui.tscn", "--puppet", "--discord=/tmp/evil", "--updates=none", "--shader-helpers=4", "--shot={}",
	"--camp=../x", "--camp=BCDFGH --pack=x", "--camp=BCDFGH\n--pack=x", "camp=BCDFGH", "", "--server=https://example.com", "--server=http://127.0.0.1.example.com",
	"--server=http://localhost@example.com", "--server=http://localhost:1@example.com", "--server=http://localhost:80/x", "x --server=http://localhost",
	"--prepares-shaders-for=" + OWN, "--prepares-shaders-for=/", "--prepares-shaders-for=",
]
const READS := "get_cmdline"
# The one place, and what runs before the game is there, which asks that one with Steam
const READERS: Array[String] = ["res://game/arguments.gd", "res://boot/boot.gd"]

func run() -> void:
	var all := PackedStringArray(TAKES + LEAVES)
	is_equal(Arguments.given(all, false, OWN), all, "other versions take all of them")
	is_equal(Arguments.given(all, true, OWN), PackedStringArray(TAKES), "Steam's only what a player needs")
	var helps := Arguments.HELPS + OWN
	is_equal(Arguments.given([helps, "--pack=x"], true, OWN + "/helpers/0/pawfire"), PackedStringArray([helps]), "and its own helpers")
	for folder: String in ["/home/ada/.local/share/pawfire-helpers/0", OWN + "/helpers", "/home/bee/helpers/0"]:
		is_equal(Arguments.given([helps], true, folder), PackedStringArray(), "which nothing else can be: " + folder)
	var readers: Array[String] = []
	for folder: String in ["res://game", "res://boot", "res://addons"]: _find(folder, readers)
	if READS in FileAccess.get_file_as_string("res://start.gd"): readers.append("res://start.gd")
	readers.sort()
	var expected := READERS.duplicate()
	expected.sort()
	is_equal(readers, expected, "nothing else reads them")

func _find(folder: String, into: Array[String]) -> void:
	for name in DirAccess.get_files_at(folder): if name.ends_with(".gd") and READS in FileAccess.get_file_as_string(folder.path_join(name)): into.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder): _find(folder.path_join(name), into)
