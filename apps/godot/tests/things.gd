extends SceneTree
# Everything made by hand comes and goes with its island: `Lamps` outlives them, and seasons change while someone's there.

const CAMPS: Array[Array] = [["huge", 153], ["huge", 5]]
const SEASONS: Array[StringName] = [&"halloween", &"easter", &"christmas", &"pride", &"valentines", &"newyear", &"summer"]
const EYES := Vector3(3, 2.5, 5)
const STEP := 0.05
# When a fire that was just lit is loudest, in seconds: at least a small flame has to be there by then
const FIRST_FLAME := 0.18
const LONGEST := 400
# The kind of what a tent is covered with, in game/island/thing.gdshaderinc
const CLOTH := 14

var problems := 0

func _init() -> void:
	_test.call_deferred()

# One that's thrown at a fire falls into it, from every side, and one next to it doesn't
func _snowball(things: Things, fire: int) -> void:
	var foot := things.flames_at(fire) + Vector3.DOWN * Things.LIGHT_ABOVE
	var falls := 0
	for i in 8:
		var from := foot + Vector3(sin(i * TAU / 8), 0.0, cos(i * TAU / 8)) * 2.6 + Vector3.UP * SnowballRules.HIGH
		var ends := SnowballLanding.of(Here.land, from, SnowballRules.aim_at(from, foot + Vector3.UP * 0.2))
		if things.douse(ends.place()) == fire: falls += 1
	_check(falls == 8, "a snowball falls into a fire, %d of 8" % falls)
	_check(things.douse(foot + Vector3(1.6, 0.0, 0.0)) == -1, "but not from next to it")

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
		var spot := things.flames_at(small)
		_check(things.flames_near(spot) == 0.0, "a fire that was just lit neither burns nor crackles")
		for i in ceili(FIRST_FLAME / STEP): things.update(STEP, camera, EYES, 1)
		var first := things.flames_near(spot)
		_check(first > 0.35 and first < 0.6, "its first flame is there with the sound of it, and small")
		for i in 100: things.update(STEP, camera, EYES, 1)
		_check(things.glow_of(small) == 1.0 and things.flames_near(spot) == 1.0, "a fire catches")
		_snowball(things, small)
		Here.set_lit(small, false)
		for i in 200: things.update(STEP, camera, EYES, 1)
		_check(things.glow_of(small) == 0.0, "a fire goes out")
		_check(things.glow_of(0) == 1.0, "the one in the middle doesn't")
		_check(things.douse(things.flames_at(small)) == -1, "a snowball does nothing to one that's out")
		for prop in Here.land.props:
			for board in prop.boards: _board(board)
			if prop.kind != &"log": continue
			var top := things.log_top(prop, prop.x, prop.z)
			_check(top > prop.y and top < prop.y + 1.5, "a log has a top")
		things.queue_free()
		await process_frame
		await process_frame
		_check(lamps.fires.is_empty() and lamps.all.is_empty(), "its lights go along with it")
	for i in 4: _tent(ThingShelf.open("island").shape("tent %d" % i))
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

# A tent is as wide as its cloth, whose lowest corners on both sides face up on the outside, for snow to lie on it down to the
# ground. Its pegs, sticks and ropes are something else.
func _tent(shape: ThingShape) -> void:
	var above := [INF, INF]
	var widest := 0.0
	for i in shape.places.size():
		if int(shape.paints.decode_half(i * 8 + 6) + 0.5) != CLOTH: continue
		var at := shape.places[i]
		widest = maxf(widest, absf(at.x))
		# Not at its front and back, where its edge is
		if absf(at.z) < 1.0 and shape.normals[i].y > 0.1: above[int(at.x > 0)] = minf(above[int(at.x > 0)], at.y)
	_check(absf(above[0] - above[1]) < 0.01, "snow lies as far down on both sides of a tent, not to %.3f and %.3f" % above)
	_check(widest < 1.8, "only its cloth is cloth, which isn't %.2f m wide" % widest)

func _check(is_right: bool, what: String) -> void:
	if is_right: return
	problems += 1
	print("not so: ", what)
