extends SceneTree
## Writes everyone's camp into `made/land`, for nobody to wait until it has grown. Anew whenever islands grow differently:
## `godot --headless --path . --script tools/bakery/land.gd`


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LandFile.FOLDER))
	LandFile.write(Land.new(Land.HUB_SIZE, Land.HUB_SEED))
	quit()
