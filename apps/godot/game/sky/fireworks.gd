class_name Fireworks
extends MultiMeshInstance3D
# Rockets that go up all around the island once it gets dark, the same ones at the same time for everyone (fireworks.ts). Here it's
# only worked out which rockets there are. The shader makes their sparks out of that, each a streak instead of a row of dots.

# A rocket may go up this often, in ms, how likely it does, and how long one lasts at most until nothing is left of it
const EVERY := 520.0
const CHANCE := 0.8
const LASTS := 5000.0
# How many of them can be in the air at once
const MOST := 10
# How far from the campfire they burst, how high up, and how far their sparks fly, in metres: right above the trees, where someone
# who looks at their character sees them
const AWAY := Vector2(80, 130)
const HIGH := Vector2(25, 42)
const REACH := Vector2(12, 20)
# How long its sparks glow, in seconds
const GLOW := Vector2(1.7, 2.6)
# What a rocket is made of, as in the shader: itself on its way up, a flash, and its sparks
const PARTS := 112
const COLORS: Array[String] = ["#ffae2b", "#ff3d5c", "#3d9dff", "#56dd62", "#b35cff", "#ffdc9c"]
# Balls, double ones, rings and hearts, by how often there are any
const BALL := 0
const DOUBLE := 1
const RING := 2
const HEART := 3
const KINDS: Array[int] = [BALL, BALL, DOUBLE, DOUBLE, RING, HEART]
const HEART_COLOR := 1
const HEART_SMALLER := 0.8
const SEED := 0x9e3779b9
# How dark it has to be for the first of their light, and for all of it
const FIRST := 0.2
const ALL := 0.6
const PRIORITY := 16

# One that went up at `at` on the server's clock in ms
class Rocket:
	extends RefCounted
	var at: float
	var spot: Vector3
	var kind: int
	# To the right for whoever is at the camp, in radians
	var way: float
	var reach: float
	var glow: float
	var color: Color
	var other: Color

var turn := 0
# What the times in the shader are counted from, on the server's clock in ms
var base := 0.0

func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = MOST * PARTS
	material_override = ShaderMaterial.new()
	material_override.shader = load("res://game/sky/fireworks.gdshader")
	material_override.render_priority = PRIORITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = Heaven.EVERYWHERE
	visible = false

# The rocket of a turn, or null
static func rocket_of(its_turn: int) -> Rocket:
	var random := PawRandom.new(its_turn * SEED)
	if random.next() > CHANCE: return null
	var one := Rocket.new()
	one.way = random.next() * TAU
	var away := random.between(AWAY.x, AWAY.y)
	one.kind = KINDS[floori(random.next() * KINDS.size())]
	one.color = SeasonLook.linear(COLORS[HEART_COLOR if one.kind == HEART else floori(random.next() * COLORS.size())])
	one.other = SeasonLook.linear(COLORS[floori(random.next() * COLORS.size())])
	one.reach = random.between(REACH.x, REACH.y) * (HEART_SMALLER if one.kind == HEART else 1.0)
	one.at = its_turn * EVERY + random.next() * EVERY * 0.6
	one.spot = Vector3(sin(one.way) * away, random.between(HIGH.x, HIGH.y), cos(one.way) * away)
	one.glow = random.between(GLOW.x, GLOW.y)
	return one

# `now` is the server's clock in ms
func update(now: float, dark: float, share := 1.0) -> void:
	var there := smoothstep(FIRST, ALL, dark)
	visible = there > 0 and share > 0
	if not visible: return
	var material: ShaderMaterial = material_override
	var newest := floori(now / EVERY)
	if newest != turn:
		turn = newest
		base = now
		launch(material)
	material.set_shader_parameter("time", (now - base) / 1000)
	material.set_shader_parameter("strength", there)
	material.set_shader_parameter("share", share)

func launch(material: ShaderMaterial) -> void:
	var spots := PackedVector4Array()
	var looks := PackedVector4Array()
	var colors := PackedVector4Array()
	for i in MOST:
		var one := rocket_of(turn - i)
		# Nothing glows for 0 seconds
		if not one: one = Rocket.new()
		spots.append(Vector4(one.spot.x, one.spot.y, one.spot.z, (one.at - base) / 1000))
		looks.append(Vector4(one.kind, one.reach, one.glow, one.way))
		for color: Color in [one.color, one.other]: colors.append(Vector4(color.r, color.g, color.b, 0))
	material.set_shader_parameter("spots", spots)
	material.set_shader_parameter("looks", looks)
	material.set_shader_parameter("colors", colors)
