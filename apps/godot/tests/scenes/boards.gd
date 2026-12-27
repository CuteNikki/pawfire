extends ShotScene
# The four tables of everyone's island with a game on each, for pictures. Next to what tools/shot asks for, `games` has what goes
# on at each: { game, moves, first, seat: whose view it is, picked, cursor }.

const LIGHT := { night = { sun_light = Vector3(0.0783, 0.1089, 0.1974), air_above = Vector3(0.0314, 0.051, 0.1471), air_below = Vector3(0.0068, 0.0084, 0.0241) } }
const GROUND := 1.6

var boards := Boards.new()
var frames := 0
var spent := 0

func _ready() -> void:
	super()
	var land: Land = preload("res://tests/boards.gd").make_land()
	Here.land = land
	for name: String in LIGHT.get(Shot.spec.get("time", "noon"), {}): RenderingServer.global_shader_parameter_set(name, LIGHT[Shot.spec.time][name])
	var shelf := ThingShelf.open("island")
	var wood := ShaderMaterial.new()
	wood.shader = load("res://game/island/thing.gdshader")
	for i in land.props.size():
		var prop := land.props[i]
		var node := MeshInstance3D.new()
		node.mesh = shelf.shape("table %d" % i).mesh()
		node.material_override = wood
		node.position = Vector3(prop.x, prop.y, prop.z)
		node.rotation.y = prop.rotation
		add_child(node)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(300, 300)
	ground.position.y = GROUND
	ground.material_override = ShaderMaterial.new()
	ground.material_override.shader = load("res://game/toon.gdshader")
	ground.material_override.set_shader_parameter("color", Color("#8fae5c"))
	add_child(ground)
	add_child(boards)
	boards.make(land)
	for at: int in Shot.spec.get("games", []).size():
		var about: Dictionary = Shot.spec.games[at]
		var moves: Array = []
		var on := BoardMatch.new(about.game)
		for spot: Variant in about.moves:
			var from: Variant = int(spot[0]) if spot is Array else null
			var to := int(spot[1] if spot is Array else spot)
			for option in on.options:
				if option.from != from or option.to != to: continue
				on.play(option)
				moves.append(option)
				break
		var state := TableRules.empty_table(about.game).merged({ seats = ["a%d" % at, "b%d" % at], moves = moves, first = about.get("first", 0) }, true)
		boards.set_table(at, { state = state, match = on })
		if about.has("seat"):
			camera.global_transform = boards.views[at].view_from(int(about.seat), camera, 1 - AtTable.PANEL / get_viewport().get_visible_rect().size.y)
		if about.has("cursor"):
			var choice := BoardChoice.new(boards, ("a%d" if on.position.turn == int(about.get("first", 0)) else "b%d") % at)
			choice.cursor = int(about.get("picked", -1))
			choice.pick(false)
			choice._set_cursor(int(about.cursor))
	for i in 200: boards.update(1 / 60.0, camera)

func _process(seconds: float) -> void:
	var began := Time.get_ticks_usec()
	boards.update(seconds, camera)
	spent += Time.get_ticks_usec() - began
	frames += 1
	if frames != 90: return
	print("%d draw calls, %d triangles, boards take %.3f ms" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), spent / 90000.0])
