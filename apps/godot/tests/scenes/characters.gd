extends ShotScene
# Characters on a plain meadow. The spec says what: `look` and `emote` for one at the player's place, `many` for that many in rows,
# each with another look, or `all` for one of every animal. `state` sets what `Animal.State` has, and `fast` is the time before it.

var animals: Array[Animal] = []
var state := Animal.State.new()
var spent := 0
var frames := 0

func pick(all: Array) -> Variant: return all[randi() % all.size()]

func other_look() -> Dictionary:
	var look: Dictionary = Shot.spec.look.duplicate()
	look.species = pick(CharacterShapes.info.species.keys())
	for part: String in ["coat", "mark"]: look[part] = pick(Paints.COATS.keys())
	for part: String in ["neckColor", "hatColor", "clothesColor", "neckMark", "hatMark", "clothesMark"]: look[part] = pick(Paints.CLOTHS.keys())
	look.pattern = pick(["plain", "socks", "tabby", "flame", "patches", "points", "mittens", "mask"])
	look.eyes = pick(Paints.EYES.keys())
	look.otherEye = look.eyes
	look.eyeShape = pick(FaceCells.EYES.slice(0, 6))
	look.mouth = pick(FaceCells.MOUTHS.slice(0, 6))
	look.hat = pick(CharacterShapes.info.hats.keys())
	look.clothes = pick(CharacterShapes.info.thickness.keys())
	look.glasses = pick(Looks.GLASSES)
	look.glassesColor = pick(Paints.CLOTHS.keys())
	look.neck = pick(["none", "collar", "bandana", "scarf"])
	look.brows = pick(["none", "dots", "lines"])
	look.lashes = pick(["none", "short", "long"])
	look.cheeks = pick(["none"] + FaceCells.CHEEKS)
	look.whiskers = pick(["none"] + FaceCells.WHISKERS)
	return look

func place(look: Dictionary, at: Vector3, yaw: float) -> Animal:
	var animal := Animal.new(look)
	animal.position = at
	animal.rotation.y = yaw
	add_child(animal)
	animals.append(animal)
	return animal

func _ready() -> void:
	super()
	seed(4)
	var spec := Shot.spec
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(300, 300)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/toon.gdshader")
	paint.set_shader_parameter("color", Color("8fbf5f"))
	ground.material_override = paint
	add_child(ground)
	for key: String in spec.get("state", {}): state.set(key, spec.state[key])
	var me := Shot.point([spec.me.x, spec.me.y, spec.me.z])
	ground.position.y = me.y
	if spec.has("all"):
		var i := 0
		for species: String in CharacterShapes.info.species:
			var look: Dictionary = spec.look.duplicate()
			if spec.all == "dressed": look = other_look()
			look.species = species
			place(look, me + Vector3((i % 7 - 3) * 1.1, 0, -1.5 * (i / 7)), spec.me.yaw)
			i += 1
	elif spec.has("many"):
		for i in int(spec.many): place(other_look(), me + Vector3((i % 11 - 5) * 1.0, 0, -1.2 * (i / 11)), spec.me.yaw)
	else: place(spec.look, me, spec.me.yaw)
	for animal in animals:
		animal.set_who("test")
		if spec.emote: animal.play(StringName(spec.emote), null, "", 1)
		for i in int(spec.get("fast", 1.0) * 60): animal.update(state, 1.0 / 60.0)

func _process(seconds: float) -> void:
	var from := Time.get_ticks_usec()
	for animal in animals:
		if Shot.spec.has("many"): animal.set_distance(animal.position.distance_to(camera.position), animals.size() > 20)
		animal.update(state, seconds)
	spent += Time.get_ticks_usec() - from
	frames += 1
	if frames == 120 and Shot.spec.has("many"): print("%d animals: %.2f ms a frame" % [animals.size(), spent / 1000.0 / frames])
