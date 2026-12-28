class_name LyingSpots
extends RefCounted
## Finds out which way someone can lie down where they stand, as that takes up the room ahead of them, where others may be.

## How far ahead of where it stands a head gets, in every way to lie, and the middle of the rest of it, in metres.
const HEAD_AHEAD := 0.58
const BODY_AHEAD := 0.25
## How far there has to be something to lie on, in metres.
const LIES_ON := 0.35
## How much room a head and a body need around their middle, and how close by anyone is looked at, in metres.
const HEAD := 0.38
const BODY := 0.24
const NEAR := 2.5
## How much higher or lower it can be there, and how far above it somebody else no longer is in the way, in metres.
const LEVEL := 0.16
const ABOVE := 1.0
## How many ways there are to try to either side.
const WAYS := 8


## The way to lie down that's closest to `yaw`, with room for that among others and things, or else the one with the most of it.
static func way_for(land: Land, things: Array[Prop], body: Body, yaw: float, one: Animal, others: Array[Animal]) -> float:
	var near: Array[Animal] = []
	for other in others:
		var is_near := Vector2(other.position.x - body.x, other.position.z - body.z).length() < NEAR
		if is_near and absf(other.position.y - body.y) < ABOVE: near.append(other)
	var best := yaw
	var fits := _fits(land, things, body, yaw)
	# Anywhere is better than inside a post or a table, even next to somebody
	var most := _room(body, yaw, one, near) if fits else -INF
	if fits and most >= 0.0: return yaw
	for i in range(1, WAYS + 1): for side: float in [1.0, -1.0]:
		var way := yaw + side * i * PI / WAYS
		var room := _room(body, way, one, near)
		if room <= most or not _is_free(land, things, body, way): continue
		if room >= 0.0: return way
		most = room
		best = way
	return best


## How much room is left between it and those who are close, in metres, and below 0 how far they'd be in each other.
static func _room(body: Body, yaw: float, one: Animal, others: Array[Animal]) -> float:
	var at := Vector2(body.x, body.z)
	var ahead := Vector2(sin(yaw), cos(yaw))
	var least := INF
	for other in others:
		var root := Vector2(other.position.x, other.position.z)
		var lies := Animal.is_lying(other.emote)
		# Whoever stands or sits has a head right above
		var head := root + (Vector2(sin(other.rotation.y), cos(other.rotation.y)) * HEAD_AHEAD if lies else Vector2.ZERO)
		var between := HEAD * 2.0 + Pats.wider(one._hat) + Pats.wider(other._hat)
		least = minf(least, (at + ahead * HEAD_AHEAD).distance_to(head) - between)
		if not lies: continue
		least = minf(least, (at + ahead * BODY_AHEAD).distance_to(head) - HEAD - BODY)
		least = minf(least, (at + ahead * HEAD_AHEAD).distance_to(root) - HEAD - BODY)
	return least


## Whether there's something under its body that way, and nothing in the way of its head. That can hang over an edge, to look down from
## a dock, but who lies across a log would float over the ground.
static func _fits(land: Land, things: Array[Prop], body: Body, yaw: float) -> bool:
	var ahead := Vector2(sin(yaw), cos(yaw))
	if Movement.free_way(land, body, ahead, HEAD_AHEAD, things) < HEAD_AHEAD: return false
	# They lie along slopes
	var slope := func(by: Vector2) -> float: return land.terrain_height(body.x + by.x, body.z + by.y) - land.terrain_height(body.x, body.z)
	if body.y - _height_ahead(land, things, body, ahead * LIES_ON) + minf(0.0, slope.call(ahead * LIES_ON)) > LEVEL: return false
	return _height_ahead(land, things, body, ahead * HEAD_AHEAD) - body.y - maxf(0.0, slope.call(ahead * HEAD_AHEAD)) <= LEVEL


static func _is_free(land: Land, things: Array[Prop], body: Body, yaw: float) -> bool:
	var ahead := Vector2(sin(yaw), cos(yaw))
	if Movement.free_way(land, body, ahead, HEAD_AHEAD, things) < HEAD_AHEAD: return false
	return absf(_height_ahead(land, things, body, ahead * HEAD_AHEAD) - body.y) <= LEVEL


static func _height_ahead(land: Land, things: Array[Prop], body: Body, by: Vector2) -> float:
	return Surfaces.surface_at(land, body.x + by.x, body.z + by.y, body.y, Movement.PROP_STEP, things).height
