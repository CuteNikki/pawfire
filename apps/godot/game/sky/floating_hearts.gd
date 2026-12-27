class_name FloatingHearts
extends MultiMeshInstance3D
# Little hearts that rise from the ground around the camp for Valentine's, the same ones for everyone (`Hearts` in valentines.ts).
# Each is only written anew when it starts somewhere else. Its shader lets it rise and turn.

const COUNT := 26
# How far from the fire they are, in metres, how often they look for a spot with nothing above it, how long one is there in
# seconds, and how big they are in metres
const AWAY := Vector2(2.2, 13)
const TRIES := 20
const LASTS := Vector2(9, 15)
const SIZE := Vector2(0.07, 0.14)
const COLORS: Array[String] = ["#f2607f", "#ff9dbb", "#d8364f"]
const SEED := 1402
# How each finds its spots
const STEP := 977
# Around the shape of one, how many corners there are, and how many rings on each side
const AROUND := 28
const RINGS := 5
const THICK := 0.42

var land: Land
var lasts := PackedFloat64Array()
var starts := PackedFloat64Array()
var sizes := PackedFloat64Array()
var rounds := PackedInt64Array()
# What the times in the shader are counted from, on the server's clock in ms
var base := -INF
# After this long they are counted from another one, as a shader has fewer digits, in ms
const LONG := 1e6

func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = make_heart()
	multimesh.instance_count = COUNT
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://game/sky/floating_hearts.gdshader")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-AWAY.y, -1, -AWAY.y) * 1.2, Vector3(AWAY.y * 2, 20, AWAY.y * 2) * 1.2)
	visible = false
	var random := PawRandom.new(SEED)
	for i in COUNT:
		multimesh.set_instance_color(i, SeasonLook.linear(COLORS[i % COLORS.size()]))
		lasts.append(random.between(LASTS.x, LASTS.y))
		starts.append(random.next())
		sizes.append(random.between(SIZE.x, SIZE.y))
		rounds.append(-1)

# `now` is the server's clock in ms
func update(now: float, share := 1.0) -> void:
	multimesh.visible_instance_count = roundi(COUNT * share)
	if absf(now - base) > LONG:
		base = now
		rounds.fill(-1)
	for i in COUNT:
		var its_round := floori(now / 1000 / lasts[i] + starts[i])
		if its_round == rounds[i]: continue
		rounds[i] = its_round
		var began := ((its_round - starts[i]) * lasts[i] * 1000 - base) / 1000
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(began, lasts[i], sizes[i]), Vector3(i * 1.7, 0, 0), Vector3.ZERO), spot_of(i, its_round)))
	(material_override as ShaderMaterial).set_shader_parameter("time", (now - base) / 1000)

func spot_of(i: int, its_round: int) -> Vector3:
	var random := PawRandom.new(i * STEP + its_round)
	var at := Vector3.ZERO
	for k in TRIES:
		var turn := random.next() * TAU
		var far := random.between(AWAY.x, AWAY.y)
		at = Vector3(sin(turn) * far, 0, cos(turn) * far)
		if not land or land.near(at.x, at.z).is_empty() and not Roofs.is_under(land, at.x, at.z): break
	if land: at.y = land.terrain_height(at.x, at.z)
	return at

# Round and thick, 1 metre from its middle to its sides: its outline, again and again on the way to its middle, where it turns into
# a circle, as its notch would go all the way through otherwise
static func make_heart() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for side: float in [1.0, -1.0]:
		var first := 0 if side > 0 else (RINGS + 1) * AROUND
		for ring in RINGS + 1:
			var part := ring * PI / 2 / RINGS
			var share := sin(part)
			for k in AROUND:
				var turn := k * TAU / AROUND
				var line := Vector2(sin(turn) ** 3, (13 * cos(turn) - 5 * cos(2 * turn) - 2 * cos(3 * turn) - cos(4 * turn)) / 16 + 0.12)
				var flat := Vector2(sin(turn) * 0.72, cos(turn) * 0.62).lerp(line, share ** 3) * share
				tool.add_vertex(Vector3(flat.x, flat.y, side * THICK * cos(part)))
		for ring in RINGS:
			for k in AROUND:
				var a := first + ring * AROUND + k
				var b := first + ring * AROUND + (k + 1) % AROUND
				for corner: int in [a, a + AROUND, b, b, a + AROUND, b + AROUND] if side > 0 else [a, b, a + AROUND, b, b + AROUND, a + AROUND]: tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()
