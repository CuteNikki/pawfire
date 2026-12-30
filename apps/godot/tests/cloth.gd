extends "res://tests/checks.gd"
# Whether what hangs down trails behind, comes to rest again, and does the same however many pictures a second there are

const RATES: Array[int] = [20, 60, 144, 360]
const LASTS := 2.0
const TURNING := 5.0
const FALLING := 5.0
# In metres and radians
const NEARLY := 0.004
const CLEARLY := 0.03
# The furthest a hem gets, for it to never look torn
const MOST := 0.3
const KNOWN := { moves = 0.4, from = 0.3, around = [0.2, 0.25, 0.2, 0.28] }

func run() -> void:
	settles()
	trails()
	sits()
	pushed()
	lifts()
	leaps()
	changes()
	only_what_hangs()
	backs()

func moved(way: Dictionary, rate := 60, seconds := LASTS, cloth := Cloth.new(KNOWN)) -> Cloth:
	for i in roundi(seconds * rate):
		cloth.update(way.get("pose", Joints.new()), way.get("speed", 0.0), way.get("turning", 0.0), way.get("rising", 0.0), 0.0, false, 1.0 / rate)
		is_true(maxf(absf(cloth.hem.x), maxf(absf(cloth.hem.y), absf(cloth.hem.w))) < MOST, "a hem gets as far as %s" % cloth.hem)
	return cloth

func settles() -> void:
	for rate in RATES:
		var cloth := moved({ speed = Animal.RUN_SPEED, turning = TURNING, rising = -FALLING }, rate)
		moved({}, rate, LASTS, cloth)
		is_true(cloth.hem.length() < NEARLY, "at %d a second it still hangs at %s" % [rate, cloth.hem])
	# Those who can't be seen move seldom
	var cloth := Cloth.new(KNOWN)
	cloth.update(Joints.new(), Animal.RUN_SPEED, 0.0, 0.0, 0.0, false, 3.0)
	is_true(cloth.hem.y < -CLEARLY and cloth.hem.length() < MOST, "after a long time it hangs at %s" % cloth.hem)

func trails() -> void:
	var usual := moved({ speed = Animal.RUN_SPEED })
	is_true(usual.hem.y < -CLEARLY, "it doesn't trail behind whoever runs")
	is_true(moved({ rising = -FALLING }).hem.w > CLEARLY, "it doesn't lift in a fall")
	is_true(moved({ turning = TURNING }).hem.z < -CLEARLY and moved({ turning = -TURNING }).hem.z > CLEARLY, "it doesn't trail behind whoever turns")
	for rate in RATES: is_true((moved({ speed = Animal.RUN_SPEED }, rate).hem - usual.hem).length() < NEARLY, "at %d a second it's somewhere else" % rate)

func sits() -> void:
	var pose := Joints.new()
	Poses.sit(pose, 0.0, 0.0)
	is_true(moved({ pose = pose, speed = Animal.RUN_SPEED }).legs.x > 0.99, "it doesn't lie in the lap of someone who sits")
	is_true(moved({}).legs.x == 0.0, "it lies in the lap of someone who stands")
	pose = Joints.new()
	Poses.lie(pose, 0.0, 0.0)
	is_true(moved({ pose = pose }).legs.x == 0.0, "it lies in the lap of someone who lies on their belly")

# A leg that steps aside would come through a hem that's still on its way there, or that's too stiff to get as far
func pushed() -> void:
	var pose := Joints.new()
	pose.left_leg_out = 0.35
	var gets := func(moves: float, after: float) -> float:
		var known := KNOWN.duplicate()
		known.moves = moves
		var hem := moved({ pose = pose }, 60, after, Cloth.new(known)).hem
		return (hem.x + hem.w) * moves
	var far: float = gets.call(0.4, LASTS)
	is_true(far > CLEARLY, "a leg pushes a hem only %.3f m aside" % far)
	is_true(absf(gets.call(0.4, 1.0 / 60.0) - far) < NEARLY, "a hem is slower than the leg that pushes it")
	is_true(absf(gets.call(0.25, LASTS) - far) < NEARLY, "a leg pushes a stiff hem less far")

# As the shader does it, with the line itself
func lifts() -> void:
	var line := RegEx.create_from_string("lifted \\+= (.*hem.*);").search(FileAccess.get_file_as_string("res://game/characters/loose_ends.gdshaderinc"))
	var lifted := Expression.new()
	is_true(line and lifted.parse(line.get_string(1), ["hem", "ENDS_SWING"]) == OK, "nothing says how far the ends of a scarf lift")
	var far := func(way: Dictionary) -> float: return lifted.execute([moved(way).hem, 1.0])
	is_true(far.call({ speed = Animal.RUN_SPEED }) < NEARLY, "the ends of a scarf lift off the chest of whoever runs")
	var usual: float = far.call({ rising = -FALLING })
	is_true(usual > CLEARLY, "the ends of a scarf don't lift in a fall")
	is_true(far.call({ speed = Animal.RUN_SPEED, rising = -FALLING }) > usual - NEARLY, "the ends of a scarf lift less in a fall while running")

func leaps() -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0))
	look.neck = "scarf"
	var animal := Animal.new(look, 0)
	var state := Animal.State.new()
	state.time = 0.0
	var go := func(count: int) -> float:
		var most := 0.0
		for i in count:
			state.time += 1000.0 / 60.0
			animal.position.z += state.speed / 60.0
			animal.update(state, 1.0 / 60.0)
			most = maxf(most, animal._cloth.hem.length())
		return most
	state.speed = Animal.RUN_SPEED
	is_true(go.call(60) > CLEARLY, "a scarf doesn't move with whoever runs")
	state.speed = 0.0
	go.call(120)
	animal.position += Vector3(30.0, 12.0, 8.0)
	animal.rotation.y += 2.5
	is_true(go.call(60) < CLEARLY, "a scarf swings after whoever is suddenly somewhere else")
	animal.free()

func changes() -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0))
	look.neck = "scarf"
	var animal := Animal.new(look, 0)
	var state := Animal.State.new()
	state.speed = Animal.RUN_SPEED
	for i in 60:
		state.time = i * 1000.0 / 60.0
		animal.update(state, 1.0 / 60.0)
	is_true(animal.figure.mesh.get_instance_shader_parameter(&"hem").length() > CLEARLY, "nobody sees how a scarf swings")
	look.neck = "none"
	animal.set_look(look)
	for one: MeshInstance3D in [animal.figure.mesh, animal.figure.caster]: for what: StringName in [&"hem", &"legs"]:
		is_equal(one.get_instance_shader_parameter(what), Vector4.ZERO, "%s without a scarf" % what)
	animal.free()

# Nobody else needs any of that
func only_what_hangs() -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0))
	for neck: String in Looks.NECKWEAR:
		look.neck = neck
		look.clothes = "none"
		var animal := Animal.new(look, 0)
		is_true((animal._cloth != null) == (neck in Cloth.ENDS), "a %s is wrong about whether it hangs" % neck)
		animal.free()

# What's on the back knows how that is turned and how thick the clothes below it are. A cape hangs down from whoever stands, and falls
# onto whoever lies there or has a swim ring on.
func backs() -> void:
	var look := Looks.parse_look(Looks.random_look(func() -> float: return 0.0))
	look.neck = "none"
	for clothes: String in Looks.CLOTHES: for back: String in Looks.BACKS:
		look.clothes = clothes
		look.back = back
		var animal := Animal.new(look, 0)
		var what := "%s with %s" % [clothes, back]
		var hangs: Dictionary = CharacterShapes.info.hangs
		is_true((animal._cloth != null) == (clothes in hangs or back in hangs), "%s is wrong about whether it hangs" % what)
		if back != "none":
			var out: Array = CharacterShapes.info.backOut[clothes]
			for one: MeshInstance3D in [animal.figure.mesh, animal.figure.caster]: is_equal(one.get_instance_shader_parameter(&"back_out"), Vector3(out[0], out[2 if back == "cape" else 1], 0.0), "how far out %s is" % what)
		animal.free()
	# Its collar and its clasp stay below what's tied over them
	look.clothes = "sweater"
	look.back = "cape"
	for neck: String in Looks.NECKWEAR:
		look.neck = neck
		var animal := Animal.new(look, 0)
		is_equal(animal.figure.mesh.get_instance_shader_parameter(&"back_out").x <= 0.0, neck != "none", "whether a cape is below a %s" % neck)
		animal.free()
	look.neck = "none"
	look.clothes = "none"
	for way: StringName in [&"stands", &"lie", &"floats"]:
		var animal := Animal.new(look, 0)
		var state := Animal.State.new()
		if way == &"lie": animal.play(way)
		if way == &"floats": animal.has_floatie = true
		for i in 120:
			state.time = i * 1000.0 / 60.0
			animal.update(state, 1.0 / 60.0)
		# It isn't told what it already is
		var told: Variant = animal.figure.mesh.get_instance_shader_parameter(&"back_turned")
		var turned: Vector4 = told if told != null else Vector4.ZERO
		is_true(absf(turned.w - float(way != &"stands")) < NEARLY, "a cape lies on the back by %.2f of someone who %s" % [turned.w, way])
		var turn := animal.trunk.hips_turn * animal.trunk.chest_turn
		is_true(Quaternion(turned.x, turned.y, turned.z, sqrt(maxf(1.0 - turned.x ** 2 - turned.y ** 2 - turned.z ** 2, 0.0))).angle_to(turn) < CLEARLY, "how the back is turned of someone who %s" % way)
		animal.free()
