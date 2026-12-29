extends Node3D
# The four tables of everyone's island with a game on each, among everything made by hand and under the sky, for pictures. Next to
# what tools/shot asks for, `games` has what goes on at each: { game, moves, first, seat: whose view it is, picked, cursor }.

const HOURS := { sunrise = 6.0, noon = 12.0, evening = 18.5, sunset = 20.1, night = 0.0 }
const STEP := 0.1
const SETTLES := 60.0

var boards := Boards.new()
var heaven := Heaven.new()
var lamps := Lamps.new()
var nature := Nature.new()
var things := Things.new()
var camera := Camera3D.new()
var eyes := Vector3(0, 2.5, 5)
var frames := 0
var spent := 0

func _ready() -> void:
	add_child(camera)
	camera.near = 0.1
	camera.far = 600
	if Shot.is_taken(): Shot.aim(camera)
	for part: Node in [heaven, lamps, nature, things]: add_child(part)
	heaven.set_shadows("simple")
	heaven.hour = HOURS[Shot.spec.get("time", "noon")]
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var land := Here.land
	await nature.maps.make(land, Pause.new(INF))
	nature.add_child(nature.terrain)
	await nature.terrain.make(nature.maps, Pause.new(INF))
	await things.make(land, Here.extras, lamps)
	things.melts = nature.melt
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
	eyes = camera.position
	for i in roundi(SETTLES / STEP):
		SharedTime.exact += STEP; heaven.update(STEP, eyes, camera)
		things.update(STEP, camera, eyes, heaven.dark)
		lamps.update(STEP, eyes)
		boards.update(STEP / 5, camera, heaven.dark)
	add_child(Shot.new())
	set_process(true)

func _init() -> void: set_process(false)

func _process(seconds: float) -> void:
	SharedTime.exact += seconds; heaven.update(seconds, eyes, camera)
	things.update(seconds, camera, eyes, heaven.dark)
	lamps.update(seconds, eyes)
	var began := Time.get_ticks_usec()
	boards.update(seconds, camera, heaven.dark)
	spent += Time.get_ticks_usec() - began
	frames += 1
	if frames != 90: return
	print("%d draw calls, %d triangles, boards take %.3f ms" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), spent / 90000.0])
