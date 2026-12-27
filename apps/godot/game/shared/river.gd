class_name River
extends RefCounted
## A river, or the brook that comes out of a pond, as the spots its middle goes through.


class Bend:
	extends Point
	## Half its width there.
	var width: float
	## How far it's from its beginning, in metres.
	var along: float
	## Which way it flows.
	var turn: float


class Pond:
	extends Point
	var radius: float


var bends: Array[Bend] = []
## Where it begins, or null if that's the sea.
var pond: Pond
var length: float:
	get: return bends[-1].along if bends else 0.0


## How far a spot is from its water, below 0 in it. `bridges` are the middles of those it's calm below, which the ground
## around it has already: leave them out for anything else, as Pawfire does.
func away(_x: float, _z: float, _bridges: Array[Point] = []) -> float:
	return INF


## How far a spot is from its middle, below 0 on its left, where `along` it that is and how wide it is there. Null if it's far
## away.
func near(_x: float, _z: float) -> Near:
	return null


class Near:
	extends RefCounted
	var distance: float
	var along: float
	var width: float
