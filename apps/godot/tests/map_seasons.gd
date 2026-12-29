extends "res://tests/checks.gd"
# The maps of islands are in the season it is: every tree says what it is for the shader, and a map that's kept is drawn again

# What an instance has for the shader, and where among its numbers
const ABOUT := 15

func run() -> void:
	var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
	_kinds()
	_shapes(land)
	_again(land)

# Whatever grows or has a roof is another one in winter
func _kinds() -> void:
	for prop_kind: StringName in [&"pine", &"oak", &"birch", &"oldTree", &"rock", &"stone", &"tent", &"shelter"]:
		is_true(IslandMap.IN_SEASON.has(prop_kind), "%s changes with the seasons" % prop_kind)
	for tree: StringName in [&"oak", &"birch", &"oldTree"]: is_true(IslandMap.IN_SEASON[tree] != IslandMap.SNOWY, "%s has colors of its own" % tree)
	# The shader has its own names for them
	var code := (load("res://game/pictures/island_things.gdshader") as Shader).code
	for one: Array in [["STAYS", IslandMap.STAYS], ["SNOWY", IslandMap.SNOWY], ["OAK", IslandMap.OAK_LIKE], ["BIRCH", IslandMap.BIRCH_LIKE], ["OLD_TREE", IslandMap.OLD_TREE_LIKE]]:
		is_true(code.contains("const int %s = %d;" % one), "%s is %d in the shader too" % one)

func _shapes(land: Land) -> void:
	var map := IslandMap.new(land)
	map._draw_things()
	var seen := {}
	@warning_ignore("integer_division")
	for i in map._shapes.size() / IslandMap.SHAPE:
		var about := map._shapes[i * IslandMap.SHAPE + ABOUT]
		is_true(about >= 0.0 and about < (IslandMap.OLD_TREE_LIKE + 1) * 2, "what the shader is told")
		seen[floori(about)] = true
	for kind in [IslandMap.SNOWY, IslandMap.OAK_LIKE, IslandMap.BIRCH_LIKE, IslandMap.OLD_TREE_LIKE]:
		is_true(seen.has(kind * 2) and seen.has(kind * 2 + 1), "both sides of kind %d are on it" % kind)
	map.free()

func _again(land: Land) -> void:
	var before := SeasonLook.now
	var maps := IslandMaps.new()
	var map := IslandMap.new(land)
	maps._kept["one"] = map
	maps.add_child(map)
	maps._drawn = SeasonLook.now
	maps._process(0)
	is_equal(map.render_target_update_mode, SubViewport.UPDATE_DISABLED, "in the same season it stays")
	SeasonLook.now = Vector4(0, 0.4, 0, 0.6)
	maps._process(0)
	is_equal(map.render_target_update_mode, SubViewport.UPDATE_WHEN_VISIBLE, "while a season comes it turns along if it's seen")
	SeasonLook.now = Vector4(0, 0, 0, 1)
	maps._process(0)
	is_equal(map.render_target_update_mode, SubViewport.UPDATE_ONCE, "it's drawn again in winter")
	SeasonLook.now = before
	maps.free()
