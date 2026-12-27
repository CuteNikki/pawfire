extends ShotScene
# What characters do with their paws, on a plain meadow. The spec has `does`: a list of what happens when, such as
# [0.5, 0, "angler", "cast", [[3, 4]]], with the time in seconds, who does it, with what, what that's told, and with what, where "#1" is the stick of the second one. `others` has
# where more characters stand, as [x, z, yaw] seen from the first one, and `seconds` for how long all of that goes on before the
# picture. `emotes` has one for each of them, `sheet` shows shapes instead: "fish", "boots" or "foods".

const STEP := 1.0 / 60.0
# Only noon and night, which is all there is to see here
const NIGHT := {
	sun_light = Vector3(0.0783, 0.1089, 0.1974), sun_way = Vector3(-0.52, 0.72, 0.46), air_above = Vector3(0.0314, 0.051, 0.1471),
	air_below = Vector3(0.0068, 0.0084, 0.0241), haze_color = Vector3(0.0212, 0.0409, 0.1301), daylight = Vector3(0.0343, 0.0561, 0.159),
}

class Someone:
	var animal: Animal
	var state := Animal.State.new()
	var lamp: Lamp
	var angler: Angler
	var skewer: Skewer
	var thrower: Thrower

var lamps := Lamps.new()
var everyone: Array[Someone] = []
var spec := Shot.spec
var now := 0.0
var left: Array = []

func _ready() -> void:
	super()
	if spec.get("time") == "night":
		for name: String in NIGHT: RenderingServer.global_shader_parameter_set(name, NIGHT[name])
		sun.look_at_from_position(NIGHT.sun_way * 60.0, Vector3.ZERO)
	var me: Dictionary = spec.get("me", { x = 3.0, y = 0.0, z = 3.0, yaw = 0.0 })
	var feet := Vector3(me.x, me.y, me.z)
	Here.land = FlatLand.new(me.y, Vector2.ZERO, spec.get("coast", INF))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(300, 300)
	ground.position = Vector3(minf(spec.get("coast", 150.0), 150.0) - 150.0, me.y, 0)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/toon.gdshader")
	paint.set_shader_parameter("color", Color("8fbf5f"))
	ground.material_override = paint
	add_child(ground)
	add_child(lamps)
	lamps.set_shadows("simple")
	var places: Array = [[0, 0, 0]] + spec.get("others", [])
	for place: Array in places: join(feet + Vector3(place[0], 0, place[1]), me.yaw + place[2])
	left = spec.get("does", [])
	left.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	while now < spec.get("seconds", 1.0): step(STEP)

func join(at: Vector3, yaw: float) -> void:
	var one := Someone.new()
	var look: Dictionary = spec.get("look", {}).duplicate()
	if everyone: look.merge({ species = "fox", coat = "smoke", lightColor = "lagoon" }, true)
	one.animal = Animal.new(look)
	one.animal.position = at
	one.animal.rotation.y = yaw
	add_child(one.animal)
	one.animal.set_who("test%d" % everyone.size())
	var emotes: Array = spec.get("emotes", [])
	if emotes.size() > everyone.size() and emotes[everyone.size()]: one.animal.play(StringName(emotes[everyone.size()]), null, "", 1)
	one.lamp = Lamp.new(one.animal, look)
	add_child(one.lamp)
	lamps.add(one.lamp.light)
	one.angler = Angler.new(one.animal)
	one.skewer = Skewer.new(one.animal)
	one.thrower = Thrower.new(one.animal)
	add_child(one.thrower)
	add_child(one.angler)
	add_child(one.skewer)
	if everyone.is_empty() and spec.get("counts"):
		one.angler.splashed.connect(func(at: Vector3, size: float) -> void: print("splashed ", at, " ", size, " at ", now))
		one.angler.showed.connect(func(caught: Dictionary) -> void: print("showed ", caught, " at ", now))
	everyone.append(one)

func step(seconds: float) -> void:
	now += seconds
	while left and left[0][0] <= now:
		var event: Array = left.pop_front()
		var who := everyone[int(event[1])]
		var arguments: Array = (event[4] if event.size() > 4 else []).map(func(one: Variant) -> Variant:
			if one is String and one.begins_with("#"): return everyone[int(one.substr(1))].skewer
			return Vector2(one[0], one[1]) if one is Array else one)
		who.get(event[2]).callv(event[3], arguments)
	for one in everyone:
		one.lamp.reach(seconds)
		one.animal.update(one.state, seconds)
	var animals: Array[Animal] = []
	for one in everyone: animals.append(one.animal)
	for one in everyone:
		one.lamp.update(seconds)
		one.angler.update(seconds)
		one.thrower.update(seconds)
		one.skewer.update(seconds, now * 1000.0, false, animals)
	var eyes := everyone[0].animal.position + Vector3.UP * 0.85
	lamps.update(seconds, eyes)

func _process(seconds: float) -> void: step(0.0 if Shot.is_taken() else seconds)
