class_name Sea
extends MeshInstance3D
# The water all around the island and in its river, which are both as high: sea.ts of Pawfire

# How far away the sea ends, in metres: well beyond what anyone sees
const ENDS := 3250.0
# In how many squares it's drawn each way, as spots on one that large would be too inexact up close
const SQUARES := 8
# Up to this much wind it's as always
const CALM := 0.35
# Far from any river, in metres, and up to how far from its middle the shader wants to know where exactly
const AWAY := 40.0
const AROUND_RIVER := 9.0
# Every so many of the island's squares
const EVERY := 2
# Out at sea, glints lie the way the wind blows, turning by up to `turns` radians every now and then. Where land is within a few
# `rings` of them, in metres, they turn along with it: all the way for ground this `steep`.
const LIES := { every = 6.0, wind = 0.12, turns = 0.45, wide = 34.0, rings = [4.0, 9.0, 16.0], corners = 12, steep = 0.09 }

var material := ShaderMaterial.new()

func make(maps: GroundMaps, pause: Pause) -> void:
	var land := maps.land
	var plane := PlaneMesh.new()
	plane.size = Vector2(ENDS, ENDS) * 2
	plane.subdivide_width = SQUARES - 1
	plane.subdivide_depth = SQUARES - 1
	mesh = plane
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100
	# Before everything else that can be seen through
	material.render_priority = -10
	material.shader = preload("res://game/island/sea.gdshader")
	var values := {
		ground = maps.smooth_heights, beaches = maps.beaches, about = maps.about, half_wide = land.half, ends = ENDS,
		river = land.river.length / 2 if land.river else 0.0, parts = 0.0 if land.river and land.river.pond else 1.0,
		flowing = await _river(land, pause),
	}
	for name: String in values: material.set_shader_parameter(name, values[name])
	await _lies(maps, pause)

# How far along and beside the middle of the river a spot is, with a pixel for every metre, and how far beside it on either side: that's a
# picture of its own, as between two spots on different sides far away from it would be its middle. Only what's in it and next to it matters.
func _river(land: Land, pause: Pause) -> ImageTexture:
	var wide := roundi(land.half * 2 / Land.CELL / EVERY) + 1
	var cell := Land.CELL * EVERY
	var half := land.river.length / 2 if land.river else 0.0
	var values := PackedFloat32Array()
	values.resize(wide * wide * 4)
	var least := PackedFloat32Array()
	least.resize(wide * wide)
	least.fill(INF)
	for i in wide * wide:
		values[i * 4] = half
		values[i * 4 + 1] = AWAY
		values[i * 4 + 2] = AWAY
	var bends: Array = land.river.bends if land.river else []
	for i in range(1, bends.size()):
		if pause.is_due(): await pause.over()
		var a: River.Bend = bends[i - 1]
		var b: River.Bend = bends[i]
		var dx := b.x - a.x
		var dz := b.z - a.z
		for row in range(maxi(0, floori((minf(a.z, b.z) - AROUND_RIVER + land.half) / cell)), mini(wide, ceili((maxf(a.z, b.z) + AROUND_RIVER + land.half) / cell) + 1)):
			for column in range(maxi(0, floori((minf(a.x, b.x) - AROUND_RIVER + land.half) / cell)), mini(wide, ceili((maxf(a.x, b.x) + AROUND_RIVER + land.half) / cell) + 1)):
				var x := column * cell - land.half
				var z := row * cell - land.half
				var at := clampf(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0, 1)
				var px := x - a.x - dx * at
				var pz := z - a.z - dz * at
				var square := px * px + pz * pz
				var there := row * wide + column
				if square >= least[there]: continue
				least[there] = square
				values[there * 4] = lerpf(a.along, b.along, at) - half
				values[there * 4 + 1] = sqrt(square) * (-1 if dx * pz - dz * px < 0 else 1)
				values[there * 4 + 2] = sqrt(square)
	var image := Image.create_from_data(wide, wide, false, Image.FORMAT_RGBAF, values.to_byte_array())
	image.convert(Image.FORMAT_RGBAH)
	return ImageTexture.create_from_image(image)

# Which way glints lie: the cosine and sine of twice the angle, for the ways between two of its pixels to be right. The ground in
# circles around a spot tells where the shore is.
func _lies(maps: GroundMaps, pause: Pause) -> void:
	var land := maps.land
	var size := roundi(land.half * 2 / LIES.every) + 1
	var values := PackedFloat32Array()
	var ring := PackedVector3Array()
	for far: float in LIES.rings:
		for i: int in LIES.corners: ring.append(Vector3(cos(i * TAU / LIES.corners), sin(i * TAU / LIES.corners), far))
	for row in size:
		for column in size:
			var x: float = column * LIES.every - land.half
			var z: float = row * LIES.every - land.half
			var wind: float = LIES.wind + (_noise(land.seed, x / LIES.wide, z / LIES.wide) - 0.5) * 2 * LIES.turns
			# How steep it is on average, and which way
			var up := Vector2.ZERO
			for one in ring:
				var height := minf(1, maps.height(roundi((x + one.x * one.z + land.half) / Land.CELL), roundi((z + one.y * one.z + land.half) / Land.CELL)))
				up += Vector2(one.x, one.y) * (height * 2 / one.z / ring.size())
			var near := smoothstep(0, LIES.steep, up.length())
			var shore := atan2(up.y, up.x) + PI / 2
			values.append(cos(wind * 2) * (1 - near) + cos(shore * 2) * near)
			values.append(sin(wind * 2) * (1 - near) + sin(shore * 2) * near)
		if pause.is_due(): await pause.over()
	var image := Image.create_from_data(size, size, false, Image.FORMAT_RGF, values.to_byte_array())
	image.convert(Image.FORMAT_RGH)
	material.set_shader_parameter("lies", ImageTexture.create_from_image(image))
	material.set_shader_parameter("lie_wide", size * LIES.every)

# The noise of packages/shared/src/math/noise.ts
static func _hash(seed: int, x: int, z: int) -> float:
	var h := ((x * 0x27d4eb2d) ^ (z * 0x165667b1) ^ seed) & 0xffffffff
	h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0xffffffff
	h = ((h ^ (h >> 12)) * 0x297a2d39) & 0xffffffff
	return (h ^ (h >> 15)) / 4294967296.0
static func _noise(seed: int, x: float, z: float) -> float:
	var cx := floori(x)
	var cz := floori(z)
	var fx := x - cx
	var fz := z - cz
	fx = fx * fx * (3 - 2 * fx)
	fz = fz * fz * (3 - 2 * fz)
	return lerpf(lerpf(_hash(seed, cx, cz), _hash(seed, cx + 1, cz), fx), lerpf(_hash(seed, cx, cz + 1), _hash(seed, cx + 1, cz + 1), fx), fz)

# It gets rough in a storm, by how windy it is from 0 to 1
func set_wind(wind: float) -> void: material.set_shader_parameter("rough", smoothstep(CALM, 1, wind))

# Goes along with the camera, for nobody to see where it ends. Its waves stay where they are.
func follow(camera: Vector3) -> void: position = Vector3(camera.x, 0, camera.z)
