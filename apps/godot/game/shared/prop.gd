class_name Prop
extends Point
## Something that stands on an island.

## What's on an island all year.
const LAND_KINDS: Array[StringName] = [
	&'pine', &'oak', &'birch', &'oldTree', &'rock', &'stone', &'log', &'campfire', &'tent', &'shelter', &'table', &'sign',
	&'rack', &'rail', &'post', &'wreck', &'lighthouse',
]
## What only stands at a camp for part of the year.
const SEASONAL_KINDS: Array[StringName] = [
	&'snowman', &'christmasTree', &'cane', &'heart', &'heartPole', &'balloons', &'eggTree', &'eggBasket', &'ribbonPole',
	&'arch', &'flagPole', &'grinningTree', &'pumpkins', &'lanternPole',
]

## One of the kinds above. What each of them is like is in `PropKinds`.
var kind: StringName
## Height of the ground it stands on.
var y: float
var rotation: float
var scale := 1.0
## Players can't get closer to its middle than this.
var radius: float
## Which of its shapes a rock has, or a shelter (see `Shelters.KINDS`), or which of the games is on a table at first.
var shape: int
## The boards of a sign, from top to bottom.
var boards: Array[Board] = []

## What `Surfaces` knows about it, worked out the first time someone comes close: one of its forms, the sine and cosine of its
## rotation, how far it reaches from its middle, and how high it is before it was scaled.
var form := -1
var ahead: float
var aside: float
var reach: float
var high: float


## A place that a sign tells the way to, for someone who comes from the camp.
class Board:
	extends RefCounted
	var name: String
	## 'left', 'ahead' or 'right'
	var way: StringName

	func _init(its_name: String, its_way: StringName) -> void:
		name = its_name
		way = its_way


static func make(
	its_kind: StringName, at_x: float, at_y: float, at_z: float, its_radius: float, its_rotation := 0.0,
	its_scale := 1.0, its_shape := 0
) -> Prop:
	var prop := Prop.new(at_x, at_z)
	prop.kind = its_kind
	prop.y = at_y
	prop.radius = its_radius
	prop.rotation = its_rotation
	prop.scale = its_scale
	prop.shape = its_shape
	return prop


static func is_seasonal(its_kind: StringName) -> bool:
	return SEASONAL_KINDS.has(its_kind)
