class_name Ghosts
extends Decorations.Moving
# They drift around the camp at night, around whatever stands there, and look at whoever sits by the fire

const COUNT := 4
# How far from the fire they are and how high up, in metres, and how long a lap takes them, in seconds
const AWAY := Vector2(9, 15)
const HIGH := Vector2(1.75, 2.1)
const LAP := 110.0
const WIDE := 0.45
# It has to be this dark for them to come out, and at the latest by then
const FROM := 0.1
const BY := 0.5

var ways: Array[PackedFloat32Array] = []
var starts := PackedFloat32Array()
var highs := PackedFloat32Array()
var copies := MultiMesh.new()
var land: Land


func make(its_land: Land, props: Array[Prop], shelf: ThingShelf, pause: Pause) -> void:
	land = its_land
	var random := PawRandom.new(1031)
	var close := Flyways.close_to(land, props, Flyways.TO + 6)
	for i in COUNT:
		ways.append(Flyways.way_around(close, lerpf(AWAY.x, AWAY.y, i / (COUNT - 1.0)), WIDE))
		starts.append(TAU * i / COUNT + random.next() * 0.6)
		highs.append(random.between(HIGH.x, HIGH.y))
		if pause.is_due(): await pause.over()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.mesh = shelf.shape("ghost").mesh()
	copies.instance_count = COUNT
	copies.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 25, 60))
	var node := FestiveSpots._many(copies, FestiveSpots._material("ghost"))
	add_child(node)


# Where one of them is at a time on the server's clock, in seconds
func place_of(which: int, time: float) -> Vector3:
	var spot := Flyways.spot_on(ways[which], starts[which] + time / LAP * TAU)
	return Vector3(spot.x, maxf(0, land.terrain_height(spot.x, spot.y)) + highs[which] + sin(time * 1.1 + which * 2.7) * 0.22, spot.y)


func move(_seconds: float, _eyes: Vector3, dark: float) -> void:
	var time := SharedTime.exact
	var there := smoothstep(FROM, BY, dark)
	visible = there > 0
	if not visible: return
	for i in COUNT:
		var turn := starts[i] + time / LAP * TAU
		var beat := i * 2.7
		var basis := Basis.from_euler(Vector3(0.12, turn + PI + sin(time * 0.4 + beat) * 0.5, sin(time * 0.9 + beat) * 0.12))
		copies.set_instance_transform(i, Transform3D(basis * maxf(there, 0.01), place_of(i, time)))
		copies.set_instance_color(i, Color(1, 1, 1, there))
