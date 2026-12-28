extends SceneTree
# Writes down what Godot calls the files that it keeps the game's compiled shaders in, which only it knows once they are drawn, for the
# first start to be shorter (game/play/shader_tour.gd). It takes a window, and an empty folder for `XDG_DATA_HOME`:
# XDG_DATA_HOME=$(mktemp -d) godot --path . --script tools/shaders/names.gd
# Best once before every release, as names change with every change of a shader. Those that aren't right do no harm.

# At most so many are there for what Godot draws by itself
const OWN := 4
# How large a file is that has nothing in it, in bytes
const EMPTY := 28

func _initialize() -> void: _write.call_deferred()

func _write() -> void:
	if _names().size() > OWN:
		print("There are some already. Set XDG_DATA_HOME to an empty folder.")
		return quit(1)
	await ShaderTour.new().run(root)
	var names := _names()
	names.sort()
	FileAccess.open(ShaderTour.NAMES, FileAccess.WRITE).store_string("\n".join(names))
	print("%d names" % names.size())
	quit()

static func _names() -> PackedStringArray:
	var names := PackedStringArray()
	for folder in DirAccess.get_directories_at(ShaderTour.CACHE):
		var at := ShaderTour.CACHE.path_join(folder)
		# Those that the tour wrote for names which aren't right anymore have stayed empty
		for file in DirAccess.get_files_at(at): if FileAccess.get_size(at.path_join(file)) > EMPTY: names.append(file.get_basename())
	return names
