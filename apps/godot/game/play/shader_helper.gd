class_name ShaderHelper
extends Node
# What one of `ShaderHelpers` does instead of being a game: it prepares one shader after the other that no other one has begun with

# The user folder of the program that it's for
var _whom: String
# Files that had something in them from the beginning, which are Godot's own
var _known := {}

func _init(whom: String) -> void: _whom = whom

func _ready() -> void:
	# As far away as asked for only works once it's there
	if DisplayServer.get_name() == "X11": get_window().position = ShaderHelpers.SETTINGS["display/window/size/initial_position"]
	var folder := _whom.path_join(ShaderHelpers.HOME.trim_prefix("user://"))
	for path in _made(): _known[path] = true
	var gallery := ShaderGallery.new()
	add_child(gallery)
	for unit in ShaderTour.units(gallery):
		# Only one of them can make a folder. If they are all gone, so is whoever it's for.
		if not unit.is_shared() or DirAccess.make_dir_absolute(folder.path_join(ShaderHelpers.TAKEN).path_join(str(unit.number))) != OK: continue
		await ShaderTour.new().go(self, gallery, unit)
		for path in _made(): if not _known.has(path): DirAccess.rename_absolute(path, _whom.path_join(path.trim_prefix("user://")))
		DirAccess.make_dir_absolute(folder.path_join(ShaderHelpers.DONE).path_join(str(unit.number)))
	get_tree().quit()

static func _made() -> PackedStringArray:
	var made := PackedStringArray()
	for folder in DirAccess.get_directories_at(ShaderTour.CACHE):
		var at := ShaderTour.CACHE.path_join(folder)
		for name in DirAccess.get_files_at(at): if FileAccess.get_size(at.path_join(name)) > ShaderTour.EMPTY_SIZE: made.append(at.path_join(name))
	return made
