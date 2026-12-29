class_name Fireflies
extends MultiMeshInstance3D
# Little lights that drift over the meadows at night, each blinking in its own time (fireflies.ts). They are written once for an
# island, and their shader moves them.

const COUNT := 110
# How far from a flower they are, and how high up, in metres
const AROUND := 2.2
const HEIGHT := Vector2(0.35, 1.7)
# How far they drift to each side and up at most, in metres, and how much of that where there's less room, down to the least
const DRIFTS := 1.1
const RISES := 0.25
const SHARES: Array[float] = [1.0, 0.7, 0.45, 0.25]
# How far from everything they stay, in metres, and how often they look for a spot with enough room
const CLEAR := 0.12
const TRIES := 16
const SEED := 77
# How dark it has to be for the first ones, and for all of them
const FIRST := 0.5
const ALL := 0.95
const PRIORITY := 15
# How long the first ones take to light up once there are flowers, in seconds
const LIGHTS_UP := 3.0

# Where each lives, and when it blinks
var homes := PackedVector3Array()
var beats := PackedFloat32Array()
# How much of the way each drifts
var shares := PackedFloat32Array()
var _lit := 0.0

func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = COUNT
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://game/sky/fireflies.gdshader")
	material_override.render_priority = PRIORITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

# Around these flowers, on an island or on none. There are none of them without flowers, as long as those are still growing.
func settle(flowers: PackedVector3Array, land: Land = null, obstacles: Obstacles = null) -> void:
	var random := PawRandom.new(SEED)
	var bounds := AABB()
	homes.clear()
	beats.clear()
	shares.clear()
	_lit = 0.0
	visible = false
	if not flowers: return
	for i in COUNT:
		var home := Vector3.ZERO
		var share := 0.0
		# Wherever it can drift the furthest
		for k in TRIES if obstacles else 1:
			var flower := flowers[floori(random.next() * flowers.size())]
			var spot := flower + Vector3(random.between(-AROUND, AROUND), random.between(HEIGHT.x, HEIGHT.y), random.between(-AROUND, AROUND))
			if land: spot.y = maxf(spot.y, _ground(land, spot) + RISES + CLEAR)
			var room := _room(obstacles, spot) if obstacles else 1.0
			if k and room <= share: continue
			home = spot
			share = room
			if share == 1: break
		homes.append(home)
		beats.append(random.next() * 100)
		shares.append(share)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(beats[i], 0, 0), Vector3(shares[i], 0, 0), Vector3.ZERO), home))
		bounds = AABB(home, Vector3.ZERO) if i == 0 else bounds.expand(home)
	custom_aabb = bounds.grow(AROUND)

# Where one is when nobody is close to it, as its shader has it
func spot(i: int, time: float) -> Vector3:
	var t := time * 0.35 + beats[i]
	return homes[i] + Vector3(sin(t) + sin(t * 1.7), sin(t * 1.3) * 0.45, cos(t * 0.9) + cos(t * 2.1)) * (0.55 * shares[i])

# How high the ground gets where one drifts
static func _ground(land: Land, spot: Vector3) -> float:
	var highest := -INF
	for x: float in [-DRIFTS, 0.0, DRIFTS]: for z: float in [-DRIFTS, 0.0, DRIFTS]: highest = maxf(highest, land.terrain_height(spot.x + x, spot.z + z))
	return maxf(0, highest)

# How much of its way it can drift from a spot without getting into anything, or 0
static func _room(obstacles: Obstacles, spot: Vector3) -> float:
	for share in SHARES: if obstacles.is_open(spot, share * DRIFTS * sqrt(2) + CLEAR): return share
	return SHARES[-1] / 2 if obstacles.is_open(spot, CLEAR) else 0.0

func update(dark: float, seconds: float, share := 1.0) -> void:
	if not homes: return
	_lit = minf(1.0, _lit + seconds / LIGHTS_UP)
	var out := smoothstep(FIRST, ALL, dark) * _lit
	visible = out > 0 and share > 0
	if not visible: return
	multimesh.visible_instance_count = ceili(COUNT * share)
	var material: ShaderMaterial = material_override
	material.set_shader_parameter("time", SharedTime.short())
	material.set_shader_parameter("strength", out)
