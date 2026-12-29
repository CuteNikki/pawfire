extends Node3D
# The sky over a plain ground with a few boxes, for tools/compare/pictures/take.ts, which has the same in Pawfire. Run by itself, a day
# goes by in half a minute.

const STEP := 0.05

var spec := Shot.spec
var heaven := Heaven.new()
var camera := Camera3D.new()
var eyes := Vector3(0, 0.85, 0)
# With `counts`, it says how much there is to draw, and how long an update takes, over so many frames
const COUNTED := 60
var frames := 0
var spent := 0

# A round island
class Round:
	extends Land
	const WIDE := 60.0
	func _init() -> void: super(&"small", 0)
	func coast_distance(x: float, z: float) -> float: return Vector2(x, z).length() - WIDE

func _ready() -> void:
	var land := Round.new()
	if Shot.is_taken(): for one: Array in spec.props: land.props.append(Prop.make(StringName(one[0]), one[1], 0, one[2], 1, one[3], 1, one[4]))
	heaven.settle(land, PackedVector3Array([Vector3.ZERO, Vector3(4, 0, 2), Vector3(-3, 0, -2)]))
	heaven.rainbow_at = Vector2(0, -10)
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	add_child(heaven)
	if not Shot.is_taken():
		camera.look_at_from_position(Vector3(0, 2.4, 5), eyes)
		make_ground([[0.5, 1.2, 0.5, 0, 0.6, 0, 0.4]], [], [])
		return
	Shot.aim(camera)
	eyes = Shot.point(spec.eyes)
	if spec.ground: make_ground(spec.boxes, spec.balls, spec.trunks)
	heaven.set_shadows(spec.shadows, spec.distance)
	# To try others
	if spec.has("bias"): heaven.sun.shadow_bias = spec.bias
	if spec.has("normal_bias"): heaven.sun.shadow_normal_bias = spec.normal_bias
	heaven.hour = spec.hour
	heaven.weather = spec.weather
	heaven.season = spec.season
	heaven.aurora = spec.aurora
	if spec.lightning: heaven.lightning = spec.lightning
	heaven.clouds.shown = spec.clouds
	heaven.now = spec.now
	heaven.precipitation.visible = spec.falls
	# Out of sight
	if not spec.flies: heaven.fireflies.position.y = -1000
	for one: Array in spec.dust: heaven.flying.burst(Vector3(one[0], one[1], one[2]), one[3])
	var signals := {}
	for name: String in ["stepped", "jumped", "landed", "brushed"]: heaven.feet.connect(name, func(..._rest: Array) -> void: signals[name] = signals.get(name, 0) + 1)
	if spec.walks: heaven.feet.ground_at = func(_pose: Pose) -> StringName: return StringName(spec.walks)
	var time := 0.0
	while time < spec.seconds:
		heaven.now = spec.now - (spec.seconds - time) * 1000
		SharedTime.exact += STEP; heaven.update(STEP, eyes, camera)
		if spec.walks: heaven.feet.follow({ me = walker(time) }, eyes, STEP, heaven)
		time += STEP
	heaven.now = spec.now
	if spec.walks: print("%s: %s" % [spec.name, signals])
	add_child(Shot.new())

func _process(seconds: float) -> void:
	if not Shot.is_taken(): heaven.hour = fmod(heaven.hour + seconds, 24)
	var start := Time.get_ticks_usec()
	SharedTime.exact += 0.0 if Shot.is_taken() else seconds
	heaven.update(0.0 if Shot.is_taken() else seconds, eyes, camera)
	spent += Time.get_ticks_usec() - start
	frames += 1
	if frames == COUNTED and spec.get("counts"):
		var count := func(what: RenderingServer.RenderingInfo) -> int: return RenderingServer.get_rendering_info(what)
		print("%s: %d draw calls, %d objects, %d triangles, an update takes %.2f ms" % [spec.name, count.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), count.call(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), count.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), spent / 1000.0 / frames])

# Someone who runs in a circle, with a hop now and then
func walker(time: float) -> Dictionary:
	const WIDE := 1.2
	const HOPS := 1.6
	var turn := time * Particles.RUN / WIDE
	var hop := maxf(0, sin(time * TAU / HOPS) - 0.4)
	var at := Vector3(sin(turn) * WIDE, hop, cos(turn) * WIDE + 1.5)
	return { pose = Pose.at(at, turn + PI / 2, Particles.RUN, hop == 0), steps = floori(time * 4) }

func make_ground(boxes: Array, balls: Array, trunks: Array) -> void:
	var sand := PlaneMesh.new()
	sand.size = Vector2(1000, 1000)
	add(sand, Vector3.ZERO, "#e5b36c", "res://game/toon.gdshader").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for box: Array in boxes:
		var shape := BoxMesh.new()
		shape.size = Vector3(box[0], box[1], box[2])
		add(shape, Vector3(box[3], box[4], box[5]), "#a8703f", "res://game/toon.gdshader").rotation.y = box[6]
	for ball: Array in balls:
		var shape := SphereMesh.new()
		shape.radius = ball[0]
		shape.height = ball[0] * 2.0
		add(shape, Vector3(ball[1], ball[2], ball[3]), "#f2b27a" if ball[4] else "#a8703f", "res://tests/scenes/soft.gdshader" if ball[4] else "res://game/toon.gdshader")
	for trunk: Array in trunks:
		var shape := CylinderMesh.new()
		shape.top_radius = trunk[0]
		shape.bottom_radius = trunk[0]
		shape.height = trunk[1]
		add(shape, Vector3(trunk[2], trunk[1] / 2.0, trunk[3]), "#a8703f", "res://game/toon.gdshader")

func add(shape: Mesh, at: Vector3, color: String, shader: String) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = load(shader)
	paint.set_shader_parameter("color", Color(color))
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = at
	node.material_override = paint
	add_child(node)
	return node
