class_name Snowballs
extends Node3D
# All snowballs in the air, and where the player's next one would go: snowballs.ts of Pawfire.
#
#   var snowballs := Snowballs.new()
#   world.add_child(snowballs)
#   snowballs.add(id, from, velocity, things)      # someone threw one. `things` are more props it can hit, as in `Extras`.
#   snowballs.end(id)                              # it hit someone, says the server. Gives back which way it went.
#   snowballs.update(seconds, my_id, everyone)     # every frame, with the `Avatar` of everyone by their id
#   snowballs.preview(aimed, things)               # { from, velocity, target } while the player has one, or {}
#   var from := Snowballs.paw_of(feet, yaw, speed)
#   Snowballs.aim(from, yaw, pitch, others)        # { velocity, target }, which is the `Pose` of whom it's for, or null

# One left a paw
signal thrown(at: Vector3)
# One of the player's own hit someone
signal hit(to: String)
# One ended somewhere else, on something &"solid", in &"branches" or in &"water", going that `way`
signal landed(at: Vector3, on: StringName, way: Vector3)
# Someone else's comes `from` somewhere and gets close to the player. The first `skip` seconds of that are over.
signal coming(closest: Vector3, from: Vector3, skip: float)

# How big someone is for a snowball, in metres: around their middle, and up to the top of them standing and lying
const WIDE := 0.34
const TALL := 1.15
const FLAT := 0.5
const BELOW_FEET := 0.05
# Whom it helps to aim at: this far away in metres, and this far beside where the player looks, in radians and metres, but never
# further to the side than this
const HELP_FAR := 24.0
const HELP_ASIDE := 0.13
const HELP_WIDE := 0.5
const HELP_MOST := 1.0
# How much more someone matters who is closer, for every metre
const HELP_CLOSER := 0.15
# Where on them, in metres above their feet
const CHEST := 0.75
# How steep it goes when the camera looks at the player as it usually does, and how that changes with it, in radians
const STEEP := 0.2
const STEEP_PITCH := 0.3
const STEEP_SHARE := 0.75
const STEEP_LEAST := -0.35
const STEEP_MOST := 0.95
# How often it's worked out whether one touches someone, in seconds of its flight, however long the frame was
const TOUCHES := 0.006
# One that comes closer is heard this long before it's closest, in seconds. That's when its sound is the loudest.
const COMING := 0.55
# Those that don't get this much closer aren't, in metres, and from which side it comes is how it was so long before, in seconds
const CLOSER := 1.5
const BEFORE := 0.15
# How exactly it's worked out when one is closest, in seconds
const CLOSEST_STEP := 0.02
# How it turns, in radians a second
const TURNS := Vector3(9.0, 0.0, 6.0)
# The dots that show where it would go, how far apart they are in seconds, and how much smaller the last ones are
const DOTS := 24
const DOTS_EVERY := 0.06
const DOTS_SIZE := 0.034
const DOTS_SMALLER := 0.5
# The ring around where it would land, how much bigger it is around the feet of someone, and how far above the ground, in metres
const RING := 0.21
const RING_THICK := 0.03
const RING_AROUND_FEET := 1.9
const RING_ABOVE := 0.03


class Flying:
	var id: String
	var from: Vector3
	var velocity: Vector3
	# Below 0 until it leaves the paw
	var time := -SnowballRules.WIND_UP
	var ends: SnowballLanding
	var ball: MeshInstance3D
	# Whether it was heard coming, or never will be
	var is_heard := false

	func way() -> Vector3: return velocity + Vector3.DOWN * SnowballRules.GRAVITY * maxf(0.0, time)


var _flying: Array[Flying] = []
var _dots := MultiMeshInstance3D.new()
var _ring := MeshInstance3D.new()
# What was shown last, as it takes a while to find out where one lands
var _shown := {}
var _lands: SnowballLanding


func _init() -> void:
	var dot := SphereMesh.new()
	dot.radius = DOTS_SIZE
	dot.height = DOTS_SIZE * 2.0
	dot.radial_segments = 8
	dot.rings = 5
	_dots.multimesh = MultiMesh.new()
	_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_dots.multimesh.mesh = dot
	_dots.multimesh.instance_count = DOTS
	var ring := TorusMesh.new()
	ring.inner_radius = RING - RING_THICK
	ring.outer_radius = RING + RING_THICK
	ring.rings = 32
	ring.ring_segments = 6
	_ring.mesh = ring
	for part: GeometryInstance3D in [_dots, _ring]:
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://game/doing/aim.gdshader")
		paint.set_shader_parameter("is_ring", part == _ring)
		paint.set_shader_parameter("radius", RING_THICK if part == _ring else DOTS_SIZE)
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visible = false
		add_child(part)


# Where a throw begins, for someone at `at` who will be there when it leaves their paw. `speed` is how fast they move, in m/s.
static func paw_of(at: Vector3, yaw: float, speed := Vector2.ZERO) -> Vector3:
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw)) * SnowballRules.AHEAD
	var aside := Vector3(-cos(yaw), 0.0, sin(yaw)) * SnowballRules.ASIDE
	return at + ahead + aside + Vector3(speed.x, 0.0, speed.y) * SnowballRules.WIND_UP + Vector3.UP * SnowballRules.HIGH


# How to throw for where the player looks: at whoever is there, where they will be by then, or else straight on, further the higher
# the camera looks. `yaw` is the way it looks and `pitch` how far down. `targets` are the avatars of the others.
static func aim(from: Vector3, yaw: float, pitch: float, targets: Array) -> Dictionary:
	var best := {}
	var least := INF
	for one: Avatar in targets:
		var pose := one.pose
		var way := Vector2(pose.x - from.x, pose.z - from.z)
		var far := way.length()
		var beside := absf(angle_difference(yaw, atan2(way.x, way.y)))
		if far > HELP_FAR or beside > minf(HELP_MOST, HELP_ASIDE + HELP_WIDE / maxf(far, 0.5)): continue
		var matters := beside * far + far * HELP_CLOSER
		if matters >= least: continue
		var velocity: Variant = _aim_at(from, pose, FLAT / 2.0 if Animal.is_lying(one.animal.emote) else CHEST, far)
		if velocity == null: continue
		best = { velocity = velocity, target = pose }
		least = matters
	if best: return best
	var up := clampf(STEEP + (STEEP_PITCH - pitch) * STEEP_SHARE, STEEP_LEAST, STEEP_MOST)
	var flat := cos(up) * SnowballRules.SPEED
	return { velocity = Vector3(sin(yaw) * flat, sin(up) * SnowballRules.SPEED, cos(yaw) * flat), target = null }


# How to hit someone who walks on until it's there, or null if they're too far away
static func _aim_at(from: Vector3, pose: Pose, high: float, far: float) -> Variant:
	var time := far / SnowballRules.SPEED
	var velocity: Variant = null
	for i in 2:
		var ahead := pose.speed * (time + SnowballRules.WIND_UP)
		var to := pose.place() + Vector3(sin(pose.yaw) * ahead, high, cos(pose.yaw) * ahead)
		velocity = SnowballRules.aim_at(from, to)
		if velocity == null: return null
		time = Vector2(to.x - from.x, to.z - from.z).length() / Vector2(velocity.x, velocity.z).length()
	return velocity


# Whether a ball at a spot touches someone
static func touches(at: Vector3, one: Avatar) -> bool:
	var away := at - one.animal.position
	var tall := FLAT if Animal.is_lying(one.animal.emote) else TALL + one.taller()
	if away.y <= -BELOW_FEET or away.y >= tall + SnowballRules.RADIUS: return false
	return Vector2(away.x, away.z).length() < WIDE + SnowballRules.RADIUS


# `things` are more props on the island that it can hit
func add(id: String, from: Vector3, velocity: Vector3, things: Array[Prop] = []) -> void:
	var one := Flying.new()
	one.id = id
	one.from = from
	one.velocity = velocity
	one.ends = SnowballLanding.of(Here.land, from, velocity, things)
	one.ball = Thrower.ball()
	add_child(one.ball)
	_flying.append(one)


# One of theirs hit someone, so it doesn't fly on. Returns the way it went.
func end(id: String) -> Vector3:
	for one in _flying:
		if one.id != id: continue
		_remove(one)
		return one.way()
	return Vector3.ZERO


func _remove(one: Flying) -> void:
	_flying.erase(one)
	one.ball.queue_free()


func clear() -> void:
	for one in _flying: one.ball.queue_free()
	_flying.clear()
	preview({})


# `mine` is the player's id, who sees best whom they hit
func update(seconds: float, mine: String, targets: Dictionary) -> void:
	for one: Flying in _flying.duplicate():
		var before := one.time
		one.time += seconds
		var me: Avatar = targets.get(mine)
		if me and one.id != mine and not one.is_heard: _listen_for(one, me.animal.position)
		if one.time < 0.0: continue
		if before < 0.0: thrown.emit(one.from)
		if one.id == mine:
			var who := _find_hit(one, maxf(0.0, before), targets)
			if who:
				hit.emit(who)
				# It's over in any case
				if one in _flying: _remove(one)
		if one not in _flying: continue
		if one.time >= one.ends.time:
			_remove(one)
			landed.emit(one.ends.place(), one.ends.hit, one.way())
			continue
		one.ball.visible = true
		one.ball.position = SnowballRules.flight_at(one.from, one.velocity, one.time)
		one.ball.rotation = TURNS * one.time


# When one is closest to a spot from `since` on, in seconds after it left the paw
static func closest_to(spot: Vector3, from: Vector3, velocity: Vector3, since: float, until: float) -> float:
	var closest := since
	var least := INF
	var time := since
	while time <= until:
		var away := SnowballRules.flight_at(from, velocity, time).distance_to(spot)
		if away < least:
			least = away
			closest = time
		time += CLOSEST_STEP
	return closest


func _listen_for(one: Flying, ears: Vector3) -> void:
	var since := maxf(0.0, one.time)
	var closest := closest_to(ears, one.from, one.velocity, since, one.ends.time)
	if closest - one.time > COMING: return
	one.is_heard = true
	var there := SnowballRules.flight_at(one.from, one.velocity, closest)
	if SnowballRules.flight_at(one.from, one.velocity, since).distance_to(ears) - there.distance_to(ears) < CLOSER: return
	coming.emit(there, SnowballRules.flight_at(one.from, one.velocity, maxf(0.0, closest - BEFORE)), COMING - (closest - one.time))


# The id of whom it touched since `time`, or nothing
func _find_hit(one: Flying, time: float, targets: Dictionary) -> String:
	var until := minf(one.time, one.ends.time)
	while time <= until:
		var at := SnowballRules.flight_at(one.from, one.velocity, time)
		for id: String in targets: if id != one.id and touches(at, targets[id]): return id
		time += TOUCHES
	return ""


# Shows where one would go that's thrown like this, and who is there
func preview(aimed: Dictionary, things: Array[Prop] = []) -> void:
	_dots.visible = not aimed.is_empty()
	if not aimed:
		_ring.visible = false
		_shown = {}
		return
	if not _shown or _shown.from != aimed.from or _shown.velocity != aimed.velocity: _show_way(aimed, things)
	var target: Pose = aimed.get("target")
	_ring.visible = target != null or _lands.hit == &"solid"
	_ring.position = (target.place() if target else _lands.place()) + Vector3.UP * RING_ABOVE
	_ring.scale = Vector3.ONE * (RING_AROUND_FEET if target else 1.0)


func _show_way(aimed: Dictionary, things: Array[Prop]) -> void:
	_shown = aimed
	_lands = SnowballLanding.of(Here.land, aimed.from, aimed.velocity, things)
	var count := 0
	while count < DOTS and (count + 1) * DOTS_EVERY < _lands.time:
		var at := SnowballRules.flight_at(aimed.from, aimed.velocity, (count + 1) * DOTS_EVERY)
		var size := 1.0 - DOTS_SMALLER * count / DOTS
		_dots.multimesh.set_instance_transform(count, Transform3D(Basis.from_scale(Vector3.ONE * size), at))
		count += 1
	_dots.multimesh.visible_instance_count = count
