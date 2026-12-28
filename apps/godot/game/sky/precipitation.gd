class_name Precipitation
extends Node3D
# Rain, snow, and the splashes on the ground (precipitation.ts). Drops and flakes fall in a box around the player that repeats, all
# in their shaders: nothing about them changes here but how many there are. Splashes are written once each.

# As wide, high and deep as the box is, in metres
const BOX := Vector3(24, 13, 24)
# It reaches further up than down from the player, by this share of its height
const RAISED := 0.25
const DROPS := 5000
# The share of the flakes that falls on a calm day. All of them only come in a blizzard.
const FLAKES := 9000
const CALM_FLAKES := 0.47
# How fast they fall, and how fast the wind takes them along in a storm, in m/s
const RAIN := { falls = 13.0, wind = 5.0 }
const SNOW := { falls = 1.1, wind = 1.6 }
const BLIZZARD := { falls = 2.6, wind = 9.0 }
# The wind turns snow into a blizzard between these, from 0 to 1
const BLOWS_FROM := 0.3
const BLOWS_TO := 1.0
# How fast it goes in a lull and how much faster in a gust, as a share of that
const IN_LULL := 0.5
const IN_GUST := 1.0
# How hard it blows all the time for those who want less motion, as a share of a gust
const EVENLY := 0.5
# Less than this can't be seen
const LEAST := 0.02

# The most roofs that can be within the box, as in the shaders, and how wide any of them is at most, in metres
const ROOFS := 6
const WIDEST_ROOF := 3.5
# Half as wide and as deep as they are, how high they are in the middle and at their edges, and which way they fall: to the sides,
# to the front, or all around
const TENT := [Vector4(1.7, 1.75, 2.3, 0.0), 0.0]
const SHELTERS := [
	[Vector4(2.15, 1.8, 3.1, 2.25), 0.0], [Vector4(3.3, 2.15, 3.25, 2.25), 1.0], [Vector4(2.55, 2.55, 3.5, 2.15), 2.0],
	[Vector4(2.35, 2.35, 2.25, 1.95), 2.0], [Vector4(2.75, 1.6, 2.75, 2.0), 2.0],
]
# They are looked for again once the player went this far, in metres
const LOOKS_AGAIN := 1.0

# Loose snow that's chased over the ground in a blizzard: how many veils of it, and how wide the box is that they are in, in metres
const VEILS := 110
const VEILS_BOX := Vector3(36, 13, 36)
# Close to the ground it's slower than what falls
const VEILS_SPEED := 0.8

# Splashes where drops land: how many at most, how far from the player, in metres, and how long one takes, in seconds
const SPLASHES := 160
const NEAR := 9.0
const TAKES := 0.38
const SHARE := 0.9
# How wide they get on land and on water, in metres
const ON_LAND := Vector2(0.06, 0.13)
const ON_WATER := Vector2(0.12, 0.28)
const LYING := 0.02

# In front of everything else that can be seen through
const PRIORITY := 20
const EVERYWHERE := AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)

# The island, or null for none, and its puddles
var land: Land
var puddles: Puddles
var rain := make_field(DROPS, "res://game/sky/rain.gdshader")
var snow := make_field(FLAKES, "res://game/sky/snow.gdshader")
var spindrift := make_field(VEILS, "res://game/sky/spindrift.gdshader")
var splashes := MultiMeshInstance3D.new()
var fallen := { rain = Vector3.ZERO, snow = Vector3.ZERO, spindrift = Vector3.ZERO }
var looked_at := Vector3.INF
var to_land := 0.0
# Whether it's known how high the ground is
var has_ground := false
var next := 0
# Its own clock, in seconds
var time := 0.0
# When the last splash is gone
var ends := 0.0

func _init() -> void:
	splashes.multimesh = MultiMesh.new()
	splashes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var ring := PlaneMesh.new()
	ring.size = Vector2(2, 2)
	splashes.multimesh.mesh = ring
	splashes.multimesh.instance_count = SPLASHES
	for i in SPLASHES: splashes.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(0, -TAKES * 2, 0), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
	prepare(splashes, "res://game/sky/splash.gdshader")
	(splashes.material_override as ShaderMaterial).set_shader_parameter("takes", TAKES)
	var veil: QuadMesh = spindrift.multimesh.mesh
	# For them to follow the ground
	veil.subdivide_width = 5
	(spindrift.material_override as ShaderMaterial).set_shader_parameter("box", VEILS_BOX)
	for part: Node in [rain, snow, spindrift, splashes]: add_child(part)

func settle(maps: GroundMaps) -> void:
	has_ground = maps != null
	if maps: maps.tell(spindrift.material_override)

static func prepare(node: MultiMeshInstance3D, shader: String) -> void:
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	material.render_priority = PRIORITY
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = EVERYWHERE
	node.visible = false

# Copies of a flat square, each with its own place in the box
static func make_field(count: int, shader: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	node.multimesh.use_custom_data = true
	var square := QuadMesh.new()
	node.multimesh.mesh = square
	node.multimesh.instance_count = count
	for i in count: node.multimesh.set_instance_custom_data(i, Color(randf(), randf(), randf()))
	prepare(node, shader)
	(node.material_override as ShaderMaterial).set_shader_parameter("box", BOX)
	return node

# `now` has how much rain, snow and wind there is, `share` is that of all particles from the settings, and `eyes` where the player
# looks at
func update(seconds: float, now: WeatherNow, eyes: Vector3, share := 1.0) -> void:
	time += seconds
	if land and eyes.distance_to(looked_at) > LOOKS_AGAIN: find_roofs(eyes)
	var blows := smoothstep(BLOWS_FROM, BLOWS_TO, now.wind)
	var gust := IN_LULL + IN_GUST * (EVENLY if WeatherNow.less_motion else Wind.gust_at(eyes))
	fall("rain", rain, now.rain * share, speed(RAIN.falls, RAIN.wind * now.wind * gust), seconds, eyes)
	fall("snow", snow, now.snow * lerpf(CALM_FLAKES, 1.0, blows) * share, speed(lerpf(SNOW.falls, BLIZZARD.falls, blows), lerpf(SNOW.wind, BLIZZARD.wind, blows) * now.wind * gust), seconds, eyes)
	fall("spindrift", spindrift, now.snow * blows * share if has_ground else 0.0, speed(0.0, BLIZZARD.wind * now.wind * gust * VEILS_SPEED), seconds, eyes)
	splash(seconds, now.rain * share, eyes)

static func speed(falls: float, wind: float) -> Vector3: return Vector3(Wind.WAY.x * wind, -falls, Wind.WAY.y * wind)

func fall(what: String, field: MultiMeshInstance3D, amount: float, way: Vector3, seconds: float, eyes: Vector3) -> void:
	field.visible = amount > LEAST
	# The box repeats, so this goes on without a jump
	fallen[what] = (fallen[what] + way * seconds).posmodv(VEILS_BOX if what == "spindrift" else BOX)
	if not field.visible: return
	field.multimesh.visible_instance_count = ceili(field.multimesh.instance_count * minf(amount, 1.0))
	var material: ShaderMaterial = field.material_override
	material.set_shader_parameter("center", eyes + Vector3.UP * BOX.y * RAISED)
	material.set_shader_parameter("fallen", fallen[what])
	material.set_shader_parameter("velocity", way)
	if what == "snow": material.set_shader_parameter("time", time)

# Keeps the rain out from under the roofs close by
func find_roofs(eyes: Vector3) -> void:
	looked_at = eyes
	var places := PackedVector4Array()
	var sizes := PackedVector4Array()
	var falls := PackedFloat32Array()
	for prop in land.props:
		if prop.kind != &"tent" and prop.kind != &"shelter" or places.size() >= ROOFS: continue
		if maxf(absf(prop.x - eyes.x), absf(prop.z - eyes.z)) > BOX.x / 2 + WIDEST_ROOF + LOOKS_AGAIN: continue
		var roof: Array = TENT if prop.kind == &"tent" else SHELTERS[prop.shape if prop.shape < SHELTERS.size() else 0]
		places.append(Vector4(prop.x, prop.y, prop.z, prop.rotation))
		sizes.append(roof[0])
		falls.append(roof[1])
	for field in [rain, snow, spindrift]:
		var material: ShaderMaterial = field.material_override
		material.set_shader_parameter("roof_count", places.size())
		if places.is_empty(): continue
		material.set_shader_parameter("roofs", places)
		material.set_shader_parameter("sizes", sizes)
		material.set_shader_parameter("falls", falls)

func splash(seconds: float, amount: float, eyes: Vector3) -> void:
	to_land += amount * SPLASHES / TAKES * SHARE * seconds
	# After a pause there's nothing to catch up with
	to_land = minf(to_land, SPLASHES)
	while to_land >= 1.0:
		to_land -= 1.0
		var turn := randf() * TAU
		var away := sqrt(randf()) * NEAR
		var x := eyes.x + cos(turn) * away
		var z := eyes.z + sin(turn) * away
		if land and Roofs.is_under(land, x, z): continue
		var height := land.floor_height(x, z, eyes.y + BOX.y) if land else 0.0
		var wide := ON_WATER if height < 0 or puddles and puddles.is_in(x, z) else ON_LAND
		# How wide it gets, and when it began, are what its shader makes of this
		var says := Basis(Vector3(randf_range(wide.x, wide.y), time, 0), Vector3.ZERO, Vector3.ZERO)
		splashes.multimesh.set_instance_transform(next, Transform3D(says, Vector3(x, maxf(0, height) + LYING, z)))
		next = (next + 1) % SPLASHES
		ends = time + TAKES
	splashes.visible = time < ends
	if splashes.visible: (splashes.material_override as ShaderMaterial).set_shader_parameter("time", time)
