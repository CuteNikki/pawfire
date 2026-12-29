class_name Movement
extends RefCounted
## How players walk, jump, wade and float. The server works out the same, so all of this has to stay as it is there.

const WALK_SPEED := 3.6
const RUN_SPEED := 6.4
const JUMP_SPEED := 6.8
const GRAVITY := 17.0
## The highest a jump gets a player above where they jumped from.
const JUMP_HEIGHT := JUMP_SPEED * JUMP_SPEED / (2 * GRAVITY)
## How fast players speed up, slow down once they let go, and do either in the air, in m/s per second.
const PUSH_START := 42.0
const PUSH_STOP := 34.0
const PUSH_AIR := 20.0
const STEP_HEIGHT := Surfaces.STEP_HEIGHT
const PLAYER_HEIGHT := Surfaces.PLAYER_HEIGHT
const PLAYER_RADIUS := 0.35
## The highest step up onto logs, rocks and tents, which are there to jump on.
const PROP_STEP := 0.2
## How fast whoever slips off an edge is moved away from it.
const SLIP_SPEED := 2.5
## How fast the campfire sends up whoever lands in it.
const HOT_SPEED := 4.5
## The steepest ground players can walk up, as height gained per metre, and what they always get up, in metres.
const MAX_SLOPE := 1.3
const LEAST_CLIMB := 0.02
## How far into something still counts as beside it, in metres.
const TOUCHING := 0.15

const WADE_DEPTH := Land.WADE_DEPTH
## How much slower players get in water up to their chin, as a part of their speed.
const WADING := 0.45
## How far a floatie lets someone sink in, in metres.
const FLOAT_DEPTH := 0.28
## How far down whoever swims without one is, with their chin just above the water, in metres.
const SWIM_DEPTH := WADE_DEPTH + 0.03
## Where the steep edge under water ends. Whoever is in that is carried up to there, however short a frame is.
const EDGE_DEPTH := LandTerrain.SHALLOW_FLOOR
## The furthest down anyone sinks.
const SINK_DEPTH := 1.9
## How much deeper someone with a floatie goes to get under planks, in metres.
const DUCK_DEPTH := 0.26

## How high and how far out someone who looks after the game can fly, in metres, for the whole island to be in sight. And how
## fast: as usual, or in a hurry.
const FLIGHT_TOP := 220.0
const FLIGHT_OUT := 100.0
const FLIGHT_SPEED := 9.0
const FLIGHT_FAST := 40.0

## The server lets players be this far off, in metres.
const LEEWAY := 0.3


## Moves a player by one frame, changing `body`. `things` is what stands there besides the usual.
static func step(land: Land, body: Body, intent: Intent, seconds: float, things: Array[Prop] = []) -> void:
	var was_grounded := body.grounded
	_speed_up(body, intent, seconds)
	Surfaces.ground_at(land, body.x, body.z, body.y, PROP_STEP)
	var before := Surfaces.under
	var x := body.x + body.vx * seconds
	var z := body.z + body.vz * seconds

	# Walking into something stops there and then. Whoever slips off its edge gets out of it bit by bit.
	var most := sqrt(body.vx * body.vx + body.vz * body.vz) * seconds + SLIP_SPEED * seconds
	var is_pushed := false
	var close := land.near(x, z)
	for i in close.size() + things.size():
		var prop := close[i] if i < close.size() else things[i - close.size()]
		var push := Surfaces.push_out(prop, x, z, body.y, PLAYER_RADIUS, PROP_STEP)
		if not push: continue
		var part := minf(1, most / sqrt(push.x * push.x + push.z * push.z))
		x += push.x * part
		z += push.z * part
		is_pushed = true
	# Nobody bounces back from a corner they keep walking into
	if is_pushed and body.grounded and (intent.x or intent.z) \
		and (x - body.x) * body.vx + (z - body.z) * body.vz <= 0 and _is_free(land, body, things):
		x = body.x
		z = body.z

	# At the end of the sea they go along its edge, evenly
	if land.is_too_far(x, z) and not land.is_too_far(body.x, body.z):
		var on := land.within_reach(x, z)
		x = on.x
		z = on.z

	# Blocked ahead, a player slides along whichever axis is still free
	if _can_enter(land, body, x, z, intent.floats):
		body.x = x
		body.z = z
	elif _can_enter(land, body, x, body.z, intent.floats): body.x = x
	elif _can_enter(land, body, body.x, z, intent.floats): body.z = z

	var floor_height := Surfaces.ground_at(land, body.x, body.z, body.y, PROP_STEP)
	var under := Surfaces.under
	var carried_at := FLOAT_DEPTH if intent.floats else SWIM_DEPTH
	var is_floating := (intent.floats or intent.swims) and floor_height < -carried_at
	if is_floating: floor_height = -carried_at
	# There's nothing to push off from
	if body.grounded and intent.jump and not is_floating:
		body.rise = JUMP_SPEED * intent.leaps
		body.grounded = false
	# Walking down a slope or a small step keeps the feet on the ground
	if body.grounded and body.y - floor_height <= (STEP_HEIGHT if under == before else PROP_STEP):
		body.y = floor_height
		return
	if was_grounded: body.pace = maxf(WALK_SPEED, sqrt(body.vx * body.vx + body.vz * body.vz))
	body.grounded = false
	body.rise -= GRAVITY * seconds
	body.y += body.rise * seconds
	# Heads stay below the roof
	var ceiling := maxf(floor_height, Surfaces.ceiling_at(land, body.x, body.z, body.y))
	if body.y > ceiling:
		body.y = ceiling
		body.rise = minf(0, body.rise)
	if body.y > floor_height: return
	body.y = floor_height
	# Nobody stays in a fire for long
	var is_hot := under != null and under.kind == &'campfire' and not intent.is_cold
	body.rise = HOT_SPEED if is_hot else 0.0
	body.grounded = not is_hot


## Brings a player closer to the speed they want.
static func _speed_up(body: Body, intent: Intent, seconds: float) -> void:
	var speed := body.pace
	var push := PUSH_AIR
	# There's nothing to push off from in the air, so running has to start before the jump
	if body.grounded:
		speed = (RUN_SPEED if intent.run else WALK_SPEED) * (1 - WADING * clampf(-body.y / WADE_DEPTH, 0, 1))
		push = PUSH_START if intent.x or intent.z else PUSH_STOP
	var dx := intent.x * speed - body.vx
	var dz := intent.z * speed - body.vz
	var far := sqrt(dx * dx + dz * dz)
	var part := minf(1, push * seconds / (far if far else 1.0))
	body.vx += dx * part
	body.vz += dz * part


## Whether nothing is in the way right where a player is, or hardly anything.
static func _is_free(land: Land, body: Body, things: Array[Prop]) -> bool:
	for props: Array[Prop] in [land.near(body.x, body.z), things]:
		for prop in props:
			var push := Surfaces.push_out(prop, body.x, body.z, body.y, PLAYER_RADIUS, PROP_STEP)
			if push and sqrt(push.x * push.x + push.z * push.z) >= TOUCHING: return false
	return true


## Whether someone could stand right there, with nothing in the way.
static func has_room(land: Land, body: Body, things: Array[Prop]) -> bool:
	return _is_free(land, body, things) and _can_stand(land, body.x, body.z, body.y, STEP_HEIGHT, 0.0)


## How far someone could walk from where `body` is before something is in the way, in metres and at most `length`. `way` is one metre long,
## and whoever `floats` swims where it's deep.
static func free_way(land: Land, body: Body, way: Vector2, length: float, things: Array[Prop], floats := false) -> float:
	var walks := Body.new()
	walks.x = body.x
	walks.y = body.y
	walks.z = body.z
	walks.grounded = true
	var gone := 0.0
	while gone < length:
		var next := minf(length, gone + PATH_STEP)
		var x := body.x + way.x * next
		var z := body.z + way.y * next
		if not _can_enter(land, walks, x, z, floats): return gone
		walks.x = x
		walks.z = z
		walks.y = Surfaces.surface_at(land, x, z, walks.y, PROP_STEP, things).height
		if floats: walks.y = maxf(walks.y, -FLOAT_DEPTH)
		if not _is_free(land, walks, things): return gone
		gone = next
	return length

const PATH_STEP := 0.1


static func _can_enter(land: Land, body: Body, x: float, z: float, floats: bool) -> bool:
	# In the air nobody gets up a step, only over it
	var highest := STEP_HEIGHT if body.grounded else PROP_STEP
	var floor_height := land.floor_height(x, z, body.y + highest)
	if not _can_stand(land, x, z, maxf(body.y, floor_height), highest, DUCK_DEPTH if floats else 0.0): return false
	var climb := floor_height - maxf(body.y, -EDGE_DEPTH)
	if climb <= 0: return true
	# The edge of planks is a step, anything else a slope
	if climb <= highest and land.deck_at(x, z): return true
	var dx := x - body.x
	var dz := z - body.z
	return climb <= maxf(LEAST_CLIMB, sqrt(dx * dx + dz * dz) * MAX_SLOPE)


## Whether a player at `y` can be at a spot: not too far out, and not inside any planks.
static func _can_stand(land: Land, x: float, z: float, y: float, highest: float, ducking: float) -> bool:
	return not land.is_too_far(x, z) and Surfaces.has_room(land, x, z, y, highest, ducking)


## Whether the server believes someone that they are somewhere.
static func is_reachable(land: Land, x: float, y: float, z: float) -> bool:
	var floor_height := land.floor_height(x, z, y + STEP_HEIGHT)
	if not _can_stand(land, x, z, maxf(y, floor_height), STEP_HEIGHT, DUCK_DEPTH): return false
	return y >= maxf(floor_height, -SINK_DEPTH) - LEEWAY \
		and y <= maxf(floor_height, -WADE_DEPTH) + JUMP_HEIGHT + Surfaces.HIGHEST_TOP + LEEWAY


## Whether someone with their feet there is where nobody can stand, and up to their chin in it.
static func is_deep_at(land: Land, x: float, y: float, z: float) -> bool: return y <= -WADE_DEPTH and land.is_deep(x, z, y)


## Whether someone is in the campfire, or so close above it that they feel it.
static func is_in_fire(land: Land, at: Vector3) -> bool:
	return Surfaces.is_in_fire(land, at)


static func can_fly_to(land: Land, x: float, z: float) -> bool:
	return land.out_at_sea(x, z) <= FLIGHT_OUT


## The same as `is_reachable` for someone who flies, whom nothing is in the way of.
static func is_in_flight(land: Land, x: float, y: float, z: float) -> bool:
	return can_fly_to(land, x, z) and y >= -SINK_DEPTH and y <= FLIGHT_TOP
