class_name Bats
extends Decorations.Moving
# They flutter in circles above the camp and the trees at night

const COUNT := 16
# How far around the fire they fly and how high up, in metres, how far those circles go in and out, and how fast they are, in m/s
const AWAY := Vector2(5, 24)
const HIGH := Vector2(5.9, 11)
const SWAYS := 0.22
const PACE := Vector2(3.2, 5.2)
const SIZE := Vector2(0.8, 1.25)
const ABOVE := 0.6
# How high they have to be to get over the trees is known for squares this wide, so many of them in a row, in metres
const SQUARE := 2.0
const ROW := 32

class Bat:
	extends RefCounted
	var far: float
	var start: float
	var high: float
	var pace: float
	var size: float
	var beat: float

var bats: Array[Bat] = []
var lowest := PackedFloat32Array()
var ground := 0.0
var copies := MultiMesh.new()


func make(land: Land, props: Array[Prop], shelf: ThingShelf, pause: Pause) -> void:
	is_animal = true
	ground = land.terrain_height(0, 0)
	var random := PawRandom.new(666)
	for i in COUNT:
		var bat := Bat.new()
		bat.beat = random.next() * 10
		bat.far = random.between(AWAY.x, AWAY.y)
		bat.start = random.next() * TAU
		bat.high = random.between(HIGH.x, HIGH.y)
		bat.pace = (1.0 if i % 3 else -1.0) * random.between(PACE.x, PACE.y) / bat.far
		bat.size = random.between(SIZE.x, SIZE.y)
		bats.append(bat)
	var close := Flyways.close_to(land, props, SQUARE * ROW / 2 + 6)
	for row in ROW:
		for i in ROW: lowest.append(Flyways.over_trees(close, (i - ROW / 2.0) * SQUARE, (row - ROW / 2.0) * SQUARE, ABOVE, SQUARE / sqrt(2)))
		if pause.is_due(): await pause.over()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = shelf.shape("bat").mesh()
	copies.instance_count = COUNT
	copies.custom_aabb = AABB(Vector3(-32, 0, -32), Vector3(64, 30, 64))
	for i in COUNT: copies.set_instance_custom_data(i, Color(bats[i].beat, 0, 0))
	add_child(FestiveSpots._many(copies, FestiveSpots._material("bat")))


func move(_seconds: float, _eyes: Vector3, dark: float) -> void:
	var time := SharedTime.exact
	var there := smoothstep(Ghosts.FROM, Ghosts.BY, dark)
	visible = there > 0
	if not visible: return
	for i in COUNT:
		var bat := bats[i]
		var at := spot(bat, time)
		copies.set_instance_transform(i, Transform3D(Basis.looking_at(spot(bat, time + 0.1) - at, Vector3.UP, true) * (bat.size * there), at))


func spot(bat: Bat, when: float) -> Vector3:
	var turn := bat.start + when * bat.pace
	var reach := bat.far * (1 + SWAYS * sin(when * 0.7 + bat.beat))
	var x := sin(turn) * reach
	var z := cos(turn) * reach
	return Vector3(x, maxf(over(x, z), ground + bat.high + sin(when * 1.3 + bat.beat) * 0.7) + sin(when * 3.1 + bat.beat * 2) * 0.22, z)


func over(x: float, z: float) -> float:
	var column := clampf(x / SQUARE + ROW / 2.0, 0, ROW - 1.001)
	var row := clampf(z / SQUARE + ROW / 2.0, 0, ROW - 1.001)
	var at := int(row) * ROW + int(column)
	var share := column - int(column)
	return lerpf(lerpf(lowest[at], lowest[at + 1], share), lerpf(lowest[at + ROW], lowest[at + ROW + 1], share), row - int(row))
