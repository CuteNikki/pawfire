class_name Extras
extends RefCounted
## What only stands at a camp for part of the year.

## An arch to walk through: how far its feet are from its middle, and how thick they are, in metres.
const ARCH := { half = 1.35, foot = 0.25 }

var _by_season := {}


func _init(land: Land) -> void:
	# Every season has the same few spots, which the ways and the tables leave free
	var tree := land.winter.tree
	var corner := land.winter.snowman
	var snowman := _extra(land, &'snowman', corner, 0.42)
	var christmas: Array[Prop] = [snowman, _extra(land, &'christmasTree', tree, 0.95, 0.95)]
	christmas.append_array(_poles(land, &'cane'))
	var heading := Exact.atan2(-tree.x, -tree.z)
	var winter: Array[Prop] = [snowman]
	var valentines: Array[Prop] = [_extra(land, &'balloons', corner, 0.25), _extra(land, &'heart', tree, 0.2)]
	valentines.append_array(_poles(land, &'heartPole'))
	var easter: Array[Prop] = [_extra(land, &'eggBasket', corner, 0.55), _extra(land, &'eggTree', tree, 0.45)]
	easter.append_array(_poles(land, &'ribbonPole'))
	var pride: Array[Prop] = [_extra(land, &'balloons', corner, 0.25)]
	for foot in 2:
		var at := tree.beside(heading, 0, ARCH.half if foot else -ARCH.half)
		pride.append(land.place(&'arch', at, ARCH.foot, heading, 1, foot))
	pride.append_array(_poles(land, &'flagPole'))
	var halloween: Array[Prop] = [_extra(land, &'pumpkins', corner, 0.6), _extra(land, &'grinningTree', tree, 0.52, 1.15)]
	halloween.append_array(_poles(land, &'lanternPole'))
	_by_season = {
		&'winter': winter,
		&'valentines': valentines,
		&'easter': easter,
		&'pride': pride,
		&'halloween': halloween,
		&'christmas': christmas,
		&'newyear': christmas,
	}


## Only players walk into these. The server lets them be anywhere, as it's their season and not their reach.
func in_season(season: StringName) -> Array[Prop]:
	return _by_season.get(season, NONE)


const NONE: Array[Prop] = []


## Everything looks towards the fire.
func _extra(land: Land, kind: StringName, spot: Point, radius: float, scale := 1.0) -> Prop:
	return land.place(kind, spot, radius, Exact.atan2(-spot.x, -spot.z), scale)


## What holds up the lights, around the camp from the left tent to the right one.
func _poles(land: Land, kind: StringName) -> Array[Prop]:
	var poles: Array[Prop] = []
	for spot in land.winter.canes: poles.append(_extra(land, kind, spot, 0.1))
	return poles
