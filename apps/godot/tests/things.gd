extends SceneTree
# Everything made by hand comes and goes with its island: `Lamps` outlives them, and seasons change while someone's there.

const CAMPS: Array[Array] = [["huge", 153], ["huge", 5]]
const SEASONS: Array[StringName] = [&"halloween", &"easter", &"christmas", &"pride", &"valentines", &"newyear", &"summer"]
const EYES := Vector3(3, 2.5, 5)
const STEP := 0.05
const LONGEST := 400

var problems := 0

func _init() -> void:
	_test.call_deferred()

func _test() -> void:
	var lamps := Lamps.new()
	var camera := Camera3D.new()
	root.add_child(lamps)
	root.add_child(camera)
	camera.position = Vector3(2, 6, 16)
	for camp in CAMPS:
		Here.move_to(StringName(camp[0]), camp[1])
		var things := Things.new()
		root.add_child(things)
		await things.make(Here.land, Here.extras, lamps)
		var tables := Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"table").size()
		_check(lamps.fires.size() == Here.land.fires.size(), "every fire has its light")
		_check(lamps.all.size() == tables, "every table has its light")
		for season in SEASONS:
			things.season = season
			var pictures := 0
			while pictures < LONGEST and not things.decorations.party and Here.extras.in_season(season):
				things.update(STEP, camera, EYES, 1)
				lamps.update(STEP, EYES)
				await process_frame
				pictures += 1
			_check(pictures < LONGEST, "%s gets there" % season)
		var small := 1
		Here.set_lit(small, true)
		for i in 100: things.update(STEP, camera, EYES, 1)
		_check(things.glow_of(small) == 1.0, "a fire catches")
		Here.set_lit(small, false)
		for i in 200: things.update(STEP, camera, EYES, 1)
		_check(things.glow_of(small) == 0.0, "a fire goes out")
		_check(things.glow_of(0) == 1.0, "the one in the middle doesn't")
		for prop in Here.land.props:
			for board in prop.boards: _board(board)
			if prop.kind != &"log": continue
			var top := things.log_top(prop, prop.x, prop.z)
			_check(top > prop.y and top < prop.y + 1.5, "a log has a top")
		things.queue_free()
		await process_frame
		await process_frame
		_check(lamps.fires.is_empty() and lamps.all.is_empty(), "its lights go along with it")
	print("%d problems" % problems)
	quit(1 if problems else 0)

# Lamps shine on every sheet by itself, so twice where the name on a board and its arrow lie over each other
func _board(board: Prop.Board) -> void:
	var made := ThingBuilder.new()
	Signs._board(made, board, Transform3D.IDENTITY)
	var ends: Array[Vector2] = []
	for first in [made.places.size() - 8, made.places.size() - 4]:
		var spots := range(first, first + 4).map(func(i: int) -> float: return made.places[i].x)
		ends.append(Vector2(spots.min(), spots.max()))
	_check(ends[0].y <= ends[1].x or ends[1].y <= ends[0].x, "the name and the arrow of %s are apart" % board.name)

func _check(is_right: bool, what: String) -> void:
	if is_right: return
	problems += 1
	print("not so: ", what)
