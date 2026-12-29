class_name GivingWay
extends RefCounted
# Has only what may be between the camera and the player made of materials with holes for them: giving-way.ts of Pawfire.
# Whatever can have holes has to be worked out for every pixel, also behind something else, while the graphics chips of phones
# skip what's hidden otherwise. `add` everything that gives way and stays where it is, and `look` for every picture.

# What's this close to the camera may give way to it, in metres, or this far aside for each metre on the way to the player
const NEAR_CAMERA := 1.6
const ASIDE := 0.45
# Which things are close enough to ask about is only worked out again after the camera moved so far, in metres
const MOVES := 6.0

class Thing:
	extends RefCounted
	var node: GeometryInstance3D
	var middle: Vector3
	var radius: float
	var whole: Material
	var clear: Material
	var is_clear := false

var things: Array[Thing] = []
# What goes as a whole where the camera is in it
var branches := OutOfBranches.new()
var close: Array[Thing] = []
var looked_from := Vector3.INF
var looked_far := 0.0

# `whole` is what it's made of where nobody is behind it, and `clear` with the holes
func add(node: GeometryInstance3D, middle: Vector3, radius: float, whole: Material, clear: Material) -> void:
	var thing := Thing.new()
	thing.node = node
	thing.middle = middle
	thing.radius = radius
	thing.whole = whole
	thing.clear = clear
	things.append(thing)
	looked_from = Vector3.INF

func look(camera: Vector3, eyes: Vector3) -> void:
	var way := eyes - camera
	var length := maxf(way.length(), 0.001)
	if looked_from.distance_to(camera) > MOVES or looked_far < length:
		looked_from = camera
		looked_far = length + MOVES
		# Those that aren't close anymore are whole again
		for thing in close: _change(thing, false)
		close.clear()
		for thing in things:
			if thing.middle.distance_to(camera) - thing.radius < looked_far * (1 + ASIDE) + NEAR_CAMERA + MOVES: close.append(thing)
	way /= length
	for thing in close:
		var to := thing.middle - camera
		var along := clampf(to.dot(way), 0, length)
		_change(thing, (to - way * along).length() < thing.radius + maxf(NEAR_CAMERA, along * ASIDE))

func _change(thing: Thing, is_clear: bool) -> void:
	if thing.is_clear == is_clear: return
	thing.is_clear = is_clear
	thing.node.material_override = thing.clear if is_clear else thing.whole
