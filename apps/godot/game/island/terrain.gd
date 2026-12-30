class_name Terrain
extends Node3D
# The ground of the island, in pieces: those far away and those out of sight don't take much. terrain.ts of Pawfire. All pieces
# are the same flat grid, which the shader lifts up.

# How many of the island's squares a piece of ground is wide
const CELLS := 48
const SIDE := CELLS + 1
# Further away it's made of squares that are so many times as wide, by how many metres that's off by, which mostly is less than a pixel
const COARSE: Dictionary[float, int] = { 0.02: 2, 0.06: 4 }
const SKIRT := 0.7
# There's no ground where all of it is deeper than this, as nobody sees it through the water right above. From low over the shallows one
# looks through them at what's further out, though, so there's a flat bottom so much below the deepest ground, and so many times as wide as
# the island. Without it, the bright sky was there.
const UNSEEN := -3.6
const BOTTOM := { below = 0.05, wide = 3.0 }
# A fire keeps the ground around it free of snow, this far out in metres
const MELTED := 2.3
# The same around the water of a hot spring
const SPRING_MELTS := 2.0
# The most fires an island has, and a hot spring
const WARM := 7
const NOWHERE := Vector3(-1000, -1000, 0)
# How far the uneven edge of the snow gets from such a place at most, in metres
const UNEVEN := 0.8

var material := ShaderMaterial.new()
var warm := PackedVector3Array()
# Pieces with ground below a roof have a material of their own, as there's no room for all roofs of an island in one: that, where
# the roofs keep the snow away, and the numbers of all in `warm` that reach the piece
var sheltered: Array[Dictionary] = []

func make(maps: GroundMaps, pause: Pause) -> void:
	material.shader = preload("res://game/island/terrain.gdshader")
	maps.tell(material)
	var tints := PackedVector4Array()
	for nature in SeasonLook.NATURES:
		var one: Dictionary = SeasonLook.GRASS.get(nature, {})
		tints.append(SeasonLook.hue_of(one.colors[0], one.get("light", 1.0), one.share) if one else Vector4.ZERO)
	material.set_shader_parameter("tints", tints)
	warm.resize(WARM)
	warm.fill(NOWHERE)
	for spring in maps.land.springs: warm[WARM - 1] = Vector3(spring.x, spring.z, Spot.SPRING.radius + SPRING_MELTS)
	material.set_shader_parameter("fires", warm)
	var roofed := Roofs.bare_below(maps.land)
	var grid := _grid()
	var wide := CELLS * Land.CELL
	for first_row in range(0, maps.side - 1, CELLS):
		for first in range(0, maps.side - 1, CELLS):
			var low := INF
			var high := -INF
			for row in range(first_row, first_row + SIDE, 2):
				for column in range(first, first + SIDE, 2):
					var height := maps.height(column, row)
					low = minf(low, height)
					high = maxf(high, height)
			if pause.is_due(): await pause.over()
			if high < UNSEEN: continue
			var piece := MeshInstance3D.new()
			piece.mesh = grid
			piece.material_override = _material_at(Rect2(first * Land.CELL - maps.land.half, first_row * Land.CELL - maps.land.half, wide, wide), maps.land, roofed)
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.position = Vector3(first * Land.CELL - maps.land.half, 0, first_row * Land.CELL - maps.land.half)
			piece.custom_aabb = AABB(Vector3(0, low - SKIRT - 0.3, 0), Vector3(wide, high - low + SKIRT + 0.6, wide))
			add_child(piece)
	add_child(_bottom(maps.land.half * 2))

func _bottom(wide: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide * BOTTOM.wide
	var bottom := MeshInstance3D.new()
	bottom.mesh = plane
	bottom.material_override = ShaderMaterial.new()
	bottom.material_override.shader = preload("res://game/island/seabed.gdshader")
	bottom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottom.position.y = Land.SEABED - BOTTOM.below
	return bottom

# Keeps the snow away from one of the island's fires, by how much it burns, from 0 to 1
func melt(index: int, x: float, z: float, burns: float) -> void:
	var spot := Vector3(x, z, MELTED * burns)
	if index >= WARM - 1 or warm[index] == spot: return
	warm[index] = spot
	material.set_shader_parameter("fires", warm)
	for one in sheltered: if index in one.near: _tell_warm(one)

static func _reaches(at: Vector2, far: float, area: Rect2) -> bool:
	return at.distance_to(at.clamp(area.position, area.end)) < far + UNEVEN

# The material of a piece of the ground
func _material_at(area: Rect2, land: Land, roofed: Array[Vector3]) -> ShaderMaterial:
	var roofs := roofed.filter(func(one: Vector3) -> bool: return _reaches(Vector2(one.x, one.y), one.z, area))
	if roofs.is_empty(): return material
	var near: Array[int] = []
	for i in mini(land.fires.size(), WARM - 1): if _reaches(Vector2(land.fires[i].x, land.fires[i].z), MELTED, area): near.append(i)
	for spring in land.springs: if _reaches(Vector2(spring.x, spring.z), Spot.SPRING.radius + SPRING_MELTS, area): near.append(WARM - 1)
	var one := { material = material.duplicate(), roofs = roofs, near = near }
	sheltered.append(one)
	_tell_warm(one)
	return one.material

func _tell_warm(one: Dictionary) -> void:
	var places := PackedVector3Array()
	for i: int in one.near: places.append(warm[i])
	places.append_array(PackedVector3Array(one.roofs))
	places.resize(WARM)
	for i in range(one.near.size() + one.roofs.size(), WARM): places[i] = NOWHERE
	(one.material as ShaderMaterial).set_shader_parameter("fires", places)

# Its corners are cut like the island's own squares. Those of its edge are there once more, at y = -1, and hang down.
func _grid() -> ArrayMesh:
	var places := PackedVector3Array()
	for row in SIDE: for column in SIDE: places.append(Vector3(column * Land.CELL, 0, row * Land.CELL))
	var rim := PackedInt32Array()
	for i in CELLS: rim.append(i)
	for i in CELLS: rim.append(i * SIDE + CELLS)
	for i in CELLS: rim.append(CELLS * SIDE + CELLS - i)
	for i in CELLS: rim.append((CELLS - i) * SIDE)
	for corner in rim: places.append(places[corner] + Vector3.DOWN)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_INDEX] = _triangles(rim, 1)
	var coarse := {}
	for error in COARSE: coarse[error] = _triangles(rim, COARSE[error])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], coarse)
	return mesh

func _triangles(rim: PackedInt32Array, step: int) -> PackedInt32Array:
	var corners := PackedInt32Array()
	for row in range(0, CELLS, step):
		for column in range(0, CELLS, step):
			var corner := row * SIDE + column
			var right := corner + step
			var below := corner + step * SIDE
			corners.append_array([corner, right, below, right, below + step, below])
	for i in range(0, rim.size(), step):
		var next := (i + step) % rim.size()
		var down := SIDE * SIDE + i
		var next_down := SIDE * SIDE + next
		corners.append_array([rim[i], down, rim[next], rim[next], down, next_down])
	return corners
