class_name Fireworks
extends Decorations.Moving
# Rockets that go up all around the island once it gets dark on New Year, the same ones at the same time for everyone. Everything
# but when and where they go up is worked out in fireworks.gdshader.

# A rocket may go up this often, in ms, how likely it does, and how long one lasts at most
const EVERY := 520.0
const CHANCE := 0.8
const MOST := 10
# How far from the campfire they burst, how high up, and how far their sparks fly, in metres, and how long those glow, in seconds
const AWAY := Vector2(80, 130)
const HIGH := Vector2(25, 42)
const REACH := Vector2(12, 20)
const GLOW := Vector2(1.7, 2.6)
const SPARKS := 110
const TAIL := 4
const COLORS: Array[String] = ["#ffae2b", "#ff3d5c", "#3d9dff", "#56dd62", "#b35cff", "#ffdc9c"]
# Balls and those with another color inside are more common than rings and hearts: see fireworks.gdshader
const LOOKS: Array[int] = [0, 0, 1, 1, 2, 3]
const HEART := 3

class Rocket:
	extends RefCounted
	var at: float
	var place: Transform3D
	var glow: float
	var looks: int
	var color: Color

var clock: Callable
var rockets: Dictionary[int, Rocket] = {}
var copies := MultiMesh.new()


func _init(its_clock: Callable) -> void:
	clock = its_clock
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = _sheets()
	copies.instance_count = MOST
	copies.custom_aabb = AABB(Vector3(-160, 0, -160), Vector3(320, 80, 320))
	var paint := FestiveSpots._material("fireworks")
	paint.render_priority = 1
	add_child(FestiveSpots._many(copies, paint))


func move(_seconds: float, _eyes: Vector3, dark: float) -> void:
	visible = dark > 0.2
	if not visible: return
	var now: float = clock.call()
	var turn := floori(now / EVERY)
	for old: int in rockets.keys(): if old <= turn - MOST or old > turn: rockets.erase(old)
	var shown := 0
	for one in range(turn - MOST + 1, turn + 1):
		if not rockets.has(one): rockets[one] = _rocket(one)
		var rocket := rockets[one]
		if not rocket: continue
		var ago := (now - rocket.at) / 1000
		copies.set_instance_transform(shown, rocket.place)
		copies.set_instance_color(shown, rocket.color)
		copies.set_instance_custom_data(shown, Color(ago, rocket.glow, rocket.looks, fmod(one, 100)))
		shown += 1
	copies.visible_instance_count = shown


# That of a turn, or none
static func _rocket(turn: int) -> Rocket:
	var random := PawRandom.new((turn & PawRandom.BITS) * 0x9e3779b9)
	if random.next() > CHANCE: return null
	var made := Rocket.new()
	var way := random.next() * TAU
	var away := random.between(AWAY.x, AWAY.y)
	made.looks = LOOKS[int(random.next() * LOOKS.size())]
	made.color = Color(COLORS[1] if made.looks == HEART else COLORS[int(random.next() * COLORS.size())]).srgb_to_linear()
	made.color.a = (int(random.next() * COLORS.size()) + 0.5) / COLORS.size()
	var reach := random.between(REACH.x, REACH.y) * (0.8 if made.looks == HEART else 1.0)
	made.at = turn * EVERY + random.next() * EVERY * 0.6
	made.place = Transform3D(Vector3(reach, 0, 0), Vector3.UP, Vector3(-cos(way), 0, sin(way)), Vector3(sin(way) * away, random.between(HIGH.x, HIGH.y), cos(way) * away))
	made.glow = random.between(GLOW.x, GLOW.y)
	return made


# A small sheet for each spark and what it leaves behind
static func _sheets() -> ArrayMesh:
	var places := PackedVector3Array()
	var whose := PackedVector2Array()
	var index := PackedInt32Array()
	for i in SPARKS:
		for k in TAIL:
			var first := places.size()
			places.append_array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(-1, 1, 0), Vector3(1, 1, 0)])
			for corner in 4: whose.append(Vector2(i, k))
			index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_TEX_UV2] = whose
	arrays[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
