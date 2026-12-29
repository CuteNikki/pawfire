class_name FestiveWires
extends RefCounted
# Strings of lights around the fire, from everything that holds them to the next one. They hang down in their middle, but never as
# low as someone with long ears gets who jumps up at them.

const COLOR := "#3f5a45"
# How far apart the lights are and how far below the string, in metres, and how far a string hangs down, as a share of its length
const APART := 0.42
const BELOW := 0.06
const SAG := 0.085
const OUT_OF_REACH := 3.01
const THICK := 0.012
const PIECES := 20
const SIDES := 3
const BULB := 0.05
# What tells the shader that the wind may take it: see game/island/thing.gdshaderinc
const STRING := 2.0


# `tied` is where they're tied to, in any order
static func hang(land: Land, tied: Array[Vector3], colors: Array, lights: FairyLights, joiner: ThingJoiner) -> void:
	if tied.size() < 2: return
	tied.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.x, a.z) < atan2(b.x, b.z))
	for i in tied.size():
		var from := tied[i]
		var to := tied[(i + 1) % tied.size()]
		var sag := from.distance_to(to) * SAG
		for k in range(1, 12):
			var spot := from.lerp(to, k / 12.0)
			sag = minf(sag, (spot.y - land.terrain_height(spot.x, spot.z) - OUT_OF_REACH) / _hangs(k / 12.0))
		sag = maxf(sag, 0)
		var spots := PackedVector3Array()
		for k in PIECES + 1: spots.append(from.lerp(to, float(k) / PIECES) + Vector3.DOWN * sag * _hangs(float(k) / PIECES))
		_draw(joiner, spots)
		var count := roundi(from.distance_to(to) / APART)
		for k in range(1, count):
			var spot := from.lerp(to, float(k) / count) + Vector3.DOWN * (sag * _hangs(float(k) / count) + BELOW)
			lights.add(spot, Color(colors[(k - 1) % colors.size()] as String).srgb_to_linear(), BULB, FairyLights.GLOW, FairyLights.ALL_WAYS, true, _hangs(float(k) / count))


static func _hangs(along: float) -> float: return 1 - (along * 2 - 1) ** 2


static func _draw(joiner: ThingJoiner, spots: PackedVector3Array) -> void:
	var made := ThingShape.new()
	var color := Color(COLOR).srgb_to_linear()
	var paints := PackedFloat32Array()
	var last := spots.size() - 1
	for i in spots.size():
		var way := (spots[mini(i + 1, last)] - spots[maxi(i - 1, 0)]).normalized()
		var across := way.cross(Vector3.UP).normalized()
		var up := across.cross(way)
		for side in SIDES:
			var out := across * cos(TAU * side / SIDES) + up * sin(TAU * side / SIDES)
			made.places.append(spots[i] + out * THICK)
			made.normals.append(out)
			paints.append_array([color.r, color.g, color.b, ThingBuilder.BARE])
			made.more.append_array([_hangs(float(i) / last), 0.0, 0.0, STRING])
			if i == last: continue
			var a := i * SIDES + side
			var b := i * SIDES + (side + 1) % SIDES
			made.index.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	made.paints = ThingBuilder.halves(paints)
	joiner.add(made, Transform3D.IDENTITY)
