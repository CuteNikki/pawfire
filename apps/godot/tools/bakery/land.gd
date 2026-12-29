extends SceneTree
## Writes everyone's camp into `made/land`, for nobody to wait until it has grown. Anew whenever islands grow differently:
## `godot --headless --path . --script tools/bakery/land.gd`


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LandFile.FOLDER))
	LandFile.write(Land.new(Land.HUB_SIZE, Land.HUB_SEED))
	# The coast is rounded in the file
	var land := LandFile.read(Land.HUB_SIZE, Land.HUB_SEED)
	var maps := GroundMaps.new()
	maps.land = land
	maps.side = land.side()
	maps.corners = land.terrain_corners()
	var pictures := await maps.ask(Pause.new(INF))
	ResourceSaver.save(pictures, GroundPictures.path_of(land), ResourceSaver.FLAG_COMPRESS)
	quit()
