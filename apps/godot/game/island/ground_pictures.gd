class_name GroundPictures
extends Resource
# What `GroundMaps` finds out about an island, made beforehand for everyone's camp by tools/bakery/land.gd. The heights aren't in
# here, as the land's own file has them.

@export var about: Image
@export var beaches: Image

static func path_of(land: Land) -> String: return "%s/%s-%d.ground.res" % [LandFile.FOLDER, land.size, land.seed]

# Null if there are none for that island
static func of(land: Land) -> GroundPictures:
	var path := path_of(land)
	return load(path) if ResourceLoader.exists(path) else null
