class_name Headroom
extends RefCounted
## Room for the heads of those who crouch or crawl, which are further ahead than their feet are: whatever they get close to keeps the head
## out of it as it does with someone who stands there, so they go back a little if they turn towards something.

## How far ahead of the feet the middle of a head is, for each `Pose.low`, in metres.
const AHEAD: Array[float] = [0.0, 0.42, 0.52]
## How much lower it is than when they stand, and how high above the ground something can be to go below it, in metres.
const LOWER: Array[float] = [0.0, 0.1, 0.3]
const BELOW: Array[float] = [0.0, 0.42, 0.34]
## How often to look again after a step, as there can be something in the way there too, and how far one goes back from planks, in metres.
const TRIES := 6
const BACK := 0.1
## Closer than this is there, in metres.
const CLOSE := 0.002


## How far someone who is so low has to go for their head to have room that far `ahead`, or `Vector2.INF` if there's no such place close by.
static func way_to_room(land: Land, things: Array[Prop], body: Body, yaw: float, low: int, ahead: float) -> Vector2:
	var faces := Vector2(sin(yaw), cos(yaw))
	var moved := Vector2.ZERO
	for i in TRIES:
		var head := Vector2(body.x, body.z) + moved + faces * ahead
		var push := Vector2.ZERO
		for props: Array[Prop] in [land.near(head.x, head.y), things]: for prop in props:
			if _is_below(prop, body.y + BELOW[low]): continue
			var out := Surfaces.push_out(prop, head.x + push.x, head.y + push.y, body.y - LOWER[low], Movement.PLAYER_RADIUS, Movement.PROP_STEP)
			if out: push += Vector2(out.x, out.z)
		if not Surfaces.has_room(land, head.x, head.y, body.y, Movement.STEP_HEIGHT, 0.0): push -= faces * BACK
		if push.length() < CLOSE: return moved
		moved += push
	return Vector2.INF


## Whether someone could get so low there, with a step back if it takes one.
static func has_room(land: Land, things: Array[Prop], body: Body, yaw: float, low: int) -> bool:
	var way := way_to_room(land, things, body, yaw, low, AHEAD[low])
	return way == Vector2.ZERO or (way != Vector2.INF and _is_free(land, things, body, way))


## Brings someone closer to where their head has room, by `most` metres. Returns whether there's a way to get there.
static func make_room(land: Land, things: Array[Prop], body: Body, yaw: float, low: int, ahead: float, most: float) -> bool:
	var way := way_to_room(land, things, body, yaw, low, ahead)
	if way == Vector2.ZERO: return true
	if way == Vector2.INF: return false
	way = way.limit_length(most)
	if not _is_free(land, things, body, way): return false
	body.x += way.x
	body.z += way.y
	body.y = Surfaces.surface_at(land, body.x, body.z, body.y, Movement.PROP_STEP, things).height
	return true


static func _is_below(prop: Prop, height: float) -> bool: return prop.form > Surfaces.Form.ROUND and prop.y + prop.high * prop.scale <= height


static func _is_free(land: Land, things: Array[Prop], body: Body, way: Vector2) -> bool:
	var far := way.length()
	return Movement.free_way(land, body, way / far, far, things) >= far
