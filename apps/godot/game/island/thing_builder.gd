class_name ThingBuilder
extends RefCounted
# Simple shapes out of wood, put together where they are needed: docks and bridges, which have another length each time, and
# signs. What's the same on every island comes from `ThingShelf` instead. Everything added gets a line around it, and a shadow.

const THIN := 0.0001
# How wide a line is, as a share of the widest one there is: see game/island/thing.gdshaderinc
const LINE := 0.011 / 0.02
const NOWHERE := Vector2.ZERO

# As numbered in game/island/thing.gdshaderinc
enum { SNOWY = 0, BARE = 1, SNOWY_FLOOR = 2, STAYS = 3, LINES = 6, FLOOR_LINES = 7, STAYING_LINES = 9, WRITING = 24 }

var kind := SNOWY
var line_kind := LINES
var places := PackedVector3Array()
var normals := PackedVector3Array()
var paints := PackedFloat32Array()
var uvs := PackedVector2Array()
var index := PackedInt32Array()
var cast_places := PackedVector3Array()
var cast_index := PackedInt32Array()
var _color := Color.WHITE
var _begins := 0


# A box around the origin, moved by `at`. Before that, `bend` can move each spot, for which `rows` cuts it along z into so many.
func box(size: Vector3, at: Transform3D, color: Color, rows := 1, bend := Callable()) -> void:
	_begin(color)
	var half := size / 2
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var across := Vector3.BACK.cross(side)
		for row in rows + 1:
			var along := Vector3(0, 0, -half.z + size.z * row / rows)
			var normal := side
			if bend:
				var before: Vector3 = bend.call(along - Vector3(0, 0, 0.01))
				var after: Vector3 = bend.call(along + Vector3(0, 0, 0.01))
				var way := (after - before).normalized()
				normal = (side - way * side.dot(way)).normalized()
			for edge: float in [-1.0, 1.0]:
				var spot := side * half + across * edge * half + along
				_corner(at, bend.call(spot) if bend else spot, normal)
			if row > 0: _quad(places.size() - 4, places.size() - 3, places.size() - 2, places.size() - 1)
	for side: float in [-1.0, 1.0]:
		for corner: Vector2 in [Vector2(-side, -1), Vector2(side, -1), Vector2(-side, 1), Vector2(side, 1)]:
			var spot := Vector3(corner.x * half.x, corner.y * half.y, side * half.z)
			_corner(at, bend.call(spot) if bend else spot, Vector3(0, 0, side))
		_quad(places.size() - 4, places.size() - 3, places.size() - 2, places.size() - 1)
	_finish()


# A round post that stands around the origin
func post(top: float, bottom: float, height: float, sides: int, at: Transform3D, color: Color) -> void:
	_begin(color)
	var up := (bottom - top) / height
	for i in sides + 1:
		var way := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var normal := Vector3(way.x, up, way.z).normalized()
		_corner(at, way * bottom + Vector3(0, -height / 2, 0), normal)
		_corner(at, way * top + Vector3(0, height / 2, 0), normal)
		if i > 0: _quad(places.size() - 4, places.size() - 2, places.size() - 3, places.size() - 1)
	for end: float in [-1.0, 1.0]:
		var middle := places.size()
		_corner(at, Vector3(0, end * height / 2, 0), Vector3(0, end, 0))
		for i in sides + 1:
			var turn := TAU * i / sides * end
			var far := top if end > 0 else bottom
			_corner(at, Vector3(sin(turn) * far, end * height / 2, cos(turn) * far), Vector3(0, end, 0))
			if i > 0: _triangle(middle, middle + i, middle + i + 1)
	_finish()


func ball(radius: float, around: int, rows: int, at: Transform3D, color: Color) -> void:
	_begin(color)
	for row in rows + 1:
		for i in around + 1:
			var way := Vector3(sin(PI * row / rows) * sin(TAU * i / around), cos(PI * row / rows), sin(PI * row / rows) * cos(TAU * i / around))
			_corner(at, way * radius, way)
			if row == 0 or i == 0: continue
			var last := places.size() - 1
			if row > 1: _triangle(last - around - 2, last - 1, last - around - 1)
			if row < rows: _triangle(last - around - 1, last - 1, last)
	_finish()


# A flat piece that looks along +z, without any line or shadow, with a part of a picture on it
func sheet(size: Vector2, at: Transform3D, color: Color, picture: Rect2, turned := 0.0) -> void:
	_color = color
	var was := kind
	kind = WRITING
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		var on_picture := (corner * Vector2(0.5, -0.5)).rotated(-turned) + Vector2(0.5, 0.5)
		_corner(at, Vector3(corner.x * size.x / 2, corner.y * size.y / 2, 0), Vector3(0, 0, 1), picture.position + on_picture * picture.size)
	kind = was
	var first := places.size() - 4
	index.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])


func shape() -> ThingShape:
	var made := ThingShape.new()
	made.places = places
	made.normals = normals
	made.paints = halves(paints)
	made.uvs = uvs
	made.index = index
	made.cast_places = cast_places
	made.cast_index = cast_index
	return made


# As half floats, which is what corners have
static func halves(numbers: PackedFloat32Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(numbers.size() * 2)
	for i in numbers.size(): bytes.encode_half(i * 2, numbers[i])
	return bytes


func _begin(color: Color) -> void:
	_color = color
	_begins = index.size()


func _corner(at: Transform3D, spot: Vector3, normal: Vector3, uv := NOWHERE) -> void:
	places.append(at * spot)
	normals.append((at.basis * normal).normalized())
	paints.append_array([_color.r, _color.g, _color.b, kind])
	uvs.append(uv)


# The front of a triangle is where its corners go around clockwise. Whatever way they were given, it's outside.
func _triangle(a: int, b: int, c: int) -> void:
	var faces := (places[b] - places[a]).cross(places[c] - places[a])
	if faces.length_squared() < THIN * THIN * THIN: return
	index.append_array([a, c, b] if faces.dot(normals[a] + normals[b] + normals[c]) > 0 else [a, b, c])


func _quad(a: int, b: int, c: int, d: int) -> void:
	_triangle(a, b, c)
	_triangle(b, d, c)


# The same once more, inside out and with one normal for each spot, for the line around it. That's what its shadow is of, too.
func _finish() -> void:
	var spots := {}
	var hull := PackedVector3Array()
	var ways := PackedVector3Array()
	var around := PackedInt32Array()
	for i in range(_begins, index.size(), 3):
		var three := [0, 0, 0]
		for k in 3:
			var place := places[index[i + k]]
			var key := place.snappedf(THIN)
			if not spots.has(key):
				spots[key] = hull.size()
				hull.append(place)
				ways.append(Vector3.ZERO)
			three[k] = spots[key]
		var faces := (hull[three[2]] - hull[three[0]]).cross(hull[three[1]] - hull[three[0]])
		for corner: int in three: ways[corner] += faces
		around.append_array(three)
	var first := places.size()
	var cast_first := cast_places.size()
	places.append_array(hull)
	for way in ways:
		normals.append(way.normalized())
		paints.append_array([LINE, 0.0, 0.0, line_kind])
		uvs.append(NOWHERE)
	cast_places.append_array(hull)
	for i in range(0, around.size(), 3):
		index.append_array([first + around[i], first + around[i + 2], first + around[i + 1]])
		cast_index.append_array([cast_first + around[i], cast_first + around[i + 1], cast_first + around[i + 2]])
