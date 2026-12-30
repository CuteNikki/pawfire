extends "res://tests/checks.gd"
# Where players walk to for a pat, on a real island: next to every log and tent, and on top of logs, there's a place that has room and that
# they get to, and nobody pats through something or from too far away

const FRAME := 1.0 / 60
const FROM := 1.6
# The furthest away anyone without a hat can be for a pat, in metres
const FURTHEST := 1.25
const WAYS := 8
# For how many of all those pairs there may be no place at all, as from inside a tent through its wall
const NOWHERE := 0.05
const NOWHERE_ON_LOGS := 0.1

var land := Land.new(Land.HUB_SIZE, Land.HUB_SEED)
var things: Array[Prop] = []
var pairs := 0
var nowhere := 0
var seated := 0
var unreached := 0

func run() -> void:
	var one := _make("bear")
	var whom := _make("cat")
	for prop in land.props:
		if prop.kind not in [&"log", &"tent", &"rock"] or prop.y < 0.3: continue
		var top := Surfaces.surface_at(land, prop.x, prop.z, INF, 0.0).height
		for i in WAYS:
			var way := Vector2.from_angle(i * TAU / WAYS)
			# Beside it, with its side to it
			_pair(one, whom, Vector2(prop.x, prop.z) + way * (prop.radius + 0.45), i * TAU / WAYS, false, NAN, "%s %d" % [prop.kind, i])
			if prop.kind == &"log": _pair(one, whom, Vector2(prop.x, prop.z), i * TAU / WAYS, i % 2 == 0, top, "on a log %d" % i)
		if prop.kind != &"log": continue
		# As they mostly sit there
		var beyond := [pairs, nowhere]
		for along: float in [-0.5, 0.0, 0.5]: for turned: float in [0.0, PI]:
			var at := Vector2(prop.x, prop.z) + Vector2(prop.aside, -prop.ahead) * along
			_pair(one, whom, at, atan2(prop.ahead, prop.aside) + turned, true, Surfaces.surface_at(land, at.x, at.y, INF, 0.0).height, "sits on a log %.1f" % along)
		seated += pairs - beyond[0]
		unreached += nowhere - beyond[1]
	_with_a_snorkel(one, whom)
	is_true(unreached <= seated * NOWHERE_ON_LOGS, "no place for %d of %d on logs" % [unreached, seated])
	is_true(pairs > 200, "%d pairs" % pairs)
	is_true(nowhere <= pairs * NOWHERE, "no place for %d of %d" % [nowhere, pairs])
	print("  no place for %d of %d" % [nowhere, pairs])
	one.free()
	whom.free()

# From the side where the tube isn't, wherever they come from
func _with_a_snorkel(one: Animal, whom: Animal) -> void:
	var before := whom.look
	whom.set_look(before.merged({ face = "snorkel" }, true))
	whom.emote = &""
	whom.rotation.y = 0.0
	var seen := 0
	for far in range(5, 60, 3): for turn in 16:
		var at := Vector2.from_angle(turn * TAU / 16) * far
		var free := land.terrain_height(at.x, at.y) > 0.4 and land.props.all(func(prop: Prop) -> bool: return Vector2(prop.x, prop.z).distance_to(at) > prop.radius + 2.5)
		if not free or seen >= 6: continue
		seen += 1
		whom.position = Vector3(at.x, land.floor_height(at.x, at.y), at.y)
		for i in WAYS:
			var body := _body(at + Vector2.from_angle((i + 0.5) * TAU / WAYS) * FROM)
			one.position = Vector3(body.x, body.y, body.z)
			var spots := PatSpots.find(land, things, body, one, whom, [])
			var first := spots[0][-1]
			is_true(first.x < 0.0, "with a snorkel, from %d: to its right" % i)
	is_true(seen > 0, "there's an open spot")
	whom.set_look(before)

func _pair(one: Animal, whom: Animal, at: Vector2, yaw: float, sits: bool, height: float, named: String) -> void:
	whom.position = Vector3(at.x, land.floor_height(at.x, at.y) if is_nan(height) else height, at.y)
	whom.rotation.y = yaw
	whom.emote = &"sit" if sits else &""
	if is_nan(height) and not Movement.has_room(land, _body(at), things): return
	for i in WAYS:
		var from := at + Vector2.from_angle((i + 0.5) * TAU / WAYS) * FROM
		var body := _body(from)
		if not Movement.has_room(land, body, things) or absf(body.y - whom.position.y) > Errands.SAME_LEVEL: continue
		one.position = Vector3(body.x, body.y, body.z)
		pairs += 1
		if not _walks(one, whom, body, at): nowhere += 1
		else:
			var far := Vector2(body.x, body.z).distance_to(at)
			is_true(far <= FURTHEST, "%s from %d: pats from %.2f m away" % [named, i, far])

# Goes to one place after the other as `Player` does, until a paw gets there
func _walks(one: Animal, whom: Animal, body: Body, at: Vector2) -> bool:
	for path in PatSpots.find(land, things, body, one, whom, []):
		for spot in path:
			var stuck := 0.0
			var closest := INF
			while stuck < Errands.GETS_CLOSER:
				var way := at + spot - Vector2(body.x, body.z)
				if way.length() < Player.ARRIVED and body.grounded: break
				stuck = 0.0 if way.length() < closest - 0.01 or not body.grounded else stuck + FRAME
				closest = minf(closest, way.length())
				var intent := Intent.new()
				way = way.normalized() * minf(1.0, way.length() / Player.SLOW_DOWN)
				intent.x = way.x
				intent.z = way.y
				intent.jump = path.size() == 1 and PatSpots.hops(land, things, body, at + spot, whom.position.y)
				Movement.step(land, body, intent, FRAME, things)
		one.position = Vector3(body.x, body.y, body.z)
		if PatSpots.is_close_enough(land, things, body, one, whom): return true
	return false

func _body(at: Vector2) -> Body:
	var body := Body.new()
	body.x = at.x
	body.z = at.y
	body.y = land.floor_height(at.x, at.y)
	body.grounded = true
	return body

func _make(species: String) -> Animal:
	var animal := Animal.new(Looks.random_look(PawRandom.new(4).next).merged({ species = species, hat = "none", clothes = "none", neck = "none" }, true))
	root.add_child(animal)
	return animal
