class_name Fireflies
extends MultiMeshInstance3D
# Little lights that drift over the meadows at night, each blinking in its own time (fireflies.ts). They are written once for an
# island, and their shader moves them.

const COUNT := 110
# How far from a flower they are, and how high up, in metres
const AROUND := 2.2
const HEIGHT := Vector2(0.35, 1.7)
# How far they drift at most, in metres, and how often they look for a spot that keeps them out of tents
const DRIFTS := 1.1
const TRIES := 12
const SEED := 77
# How dark it has to be for the first ones, and for all of them
const FIRST := 0.5
const ALL := 0.95
const PRIORITY := 15

var time := 0.0

func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = COUNT
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://game/sky/fireflies.gdshader")
	material_override.render_priority = PRIORITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false

# Around these flowers, on an island or on none
func settle(flowers: PackedVector3Array, land: Land = null) -> void:
	var random := PawRandom.new(SEED)
	var bounds := AABB()
	for i in COUNT:
		var flower := flowers[floori(random.next() * flowers.size())] if flowers else Vector3.ZERO
		var home := near(flower, random)
		for k in TRIES:
			if not land or not Roofs.is_under(land, home.x, home.z, DRIFTS): break
			home = near(flower, random)
		home.y = flower.y + random.between(HEIGHT.x, HEIGHT.y)
		multimesh.set_instance_transform_2d(i, Transform2D(Vector2(home.x, home.y), Vector2(home.z, random.next() * 100), Vector2.ZERO))
		bounds = AABB(home, Vector3.ZERO) if i == 0 else bounds.expand(home)
	custom_aabb = bounds.grow(AROUND)

static func near(flower: Vector3, random: PawRandom) -> Vector3:
	return flower + Vector3(random.between(-AROUND, AROUND), 0, random.between(-AROUND, AROUND))

func update(seconds: float, dark: float, share := 1.0) -> void:
	time += seconds
	var out := smoothstep(FIRST, ALL, dark)
	visible = out > 0 and share > 0
	if not visible: return
	multimesh.visible_instance_count = ceili(COUNT * share)
	var material: ShaderMaterial = material_override
	material.set_shader_parameter("time", time)
	material.set_shader_parameter("strength", out)
