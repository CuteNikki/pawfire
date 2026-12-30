extends "res://tests/checks.gd"
# That the world tells `Ambience` all it wants to know. Whatever it isn't told stays as it is when the game starts, which no other test notices.

const PATIENCE := 4000
const NOWHERE := "http://127.0.0.1:9"
# Longer than the world waits until it tells it again, in seconds
const A_WHILE := 1.0
const TENT := Vector2(11.4, 10.0)

var world: World

func run() -> void:
	ServerAddress.origin = NOWHERE
	Settings.change({ &"season": &"summer", &"time": &"noon" }, false)
	var main := Main.new()
	root.add_child(main)
	world = main.world
	for i in PATIENCE:
		if world.scene: break
		await process_frame
	is_true(world.scene != null, "there's an island")
	Here.move_to(&"huge", 153)
	everything()
	each()
	snowballs()
	main.queue_free()
	for i in 3: await process_frame

# Branches rustle when a snowball gets into them, with the same recording for everyone, but not the ground or a rock
func snowballs() -> void:
	var heard: Array = []
	Sounds.the().played.connect(func(name: StringName, volume: float, _pitch: float, _place: Variant) -> void: heard.append([name, volume > 0.1, Sounds.the()._last[name]]))
	var hits := func(at: Vector3, on: StringName) -> Array:
		heard.clear()
		Sounds.the()._others_at.clear()
		Sounds.listen(at + Vector3(3, 0, 0), 0.0)
		world.fight.land(at, on, Vector3.ZERO)
		return heard.filter(func(one: Array) -> bool: return one[0] == &"rustle")
	var pine: Prop = Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"pine")[0]
	var there := Vector3(pine.x + 1.0, pine.y + 2.0, pine.z)
	var first: Array = hits.call(there, &"branches")
	is_equal([first.size(), first and first[0][1]], [1, true], "a pine rustles")
	for i in 3: is_equal(hits.call(there, &"branches"), first, "and the same each time")
	var rock: Prop = Here.land.props.filter(func(prop: Prop) -> bool: return prop.kind == &"rock")[0]
	is_equal(hits.call(Vector3(rock.x, rock.y + 0.5, rock.z), &"solid"), [], "a rock doesn't")

# Whatever is wrong is right again after it has listened
func everything() -> void:
	world.listening.update(A_WHILE)
	var ambience := world.ambience
	var names: Array = (ambience.get_script() as Script).get_script_property_list().filter(func(one: Dictionary) -> bool: return one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not one.name.begins_with("_")).map(func(one: Dictionary) -> String: return one.name)
	is_true(names.size() > 10, "there's a lot to know: %s" % [names])
	var right := {}
	for name: String in names: right[name] = ambience.get(name)
	for name: String in names: ambience.set(name, _wrong(right[name]))
	world.listening.update(A_WHILE)
	for name: String in names: is_true(is_same(ambience.get(name), right[name]) or ambience.get(name) == right[name], "`%s` is told: %s, not %s" % [name, right[name], ambience.get(name)])

func _wrong(value: Variant) -> Variant:
	match typeof(value):
		TYPE_BOOL: return not value
		TYPE_FLOAT: return value + 0.37
		TYPE_STRING, TYPE_STRING_NAME: return "tent" if value != "tent" else ""
		TYPE_PACKED_VECTOR3_ARRAY: return value + PackedVector3Array([Vector3.UP])
		TYPE_DICTIONARY: return { ago = INF, shape = null, far = 1.0, turn = 0.0 }
		TYPE_NIL: return Vector3.UP
	return null

# And from the right place
func each() -> void:
	var listens := func(at: Vector3) -> Ambience:
		world.me.animal.position = at
		world.listening.update(A_WHILE)
		return world.ambience
	var ground := Vector3(TENT.x, Here.land.terrain_height(TENT.x, TENT.y), TENT.y)
	is_equal(listens.call(ground).roof, &"tent", "in a tent")
	is_equal(listens.call(ground + Vector3(0, 9, 0)).roof, &"", "above it")
	for hour: float in [5.5, 17.0]:
		world.heaven.hour = hour
		is_equal(listens.call(ground).hour, hour, "the time of day")
	is_equal(world.ambience.flies, false, "on the ground")
	world.player.flight.phase = &"up"
	is_equal(listens.call(ground).flies, true, "in the air")
