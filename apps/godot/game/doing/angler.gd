class_name Angler
extends Node3D
# Someone's fishing rod, the line it's on, and what comes up with that: Angler in fishing.ts of Pawfire.
#
#   var angler := Angler.new(animal)       # for the player and for everyone else
#   world.add_child(angler)                # not to the animal, as the line goes to the water
#   angler.splashed.connect(...)           # the bobber, a bite or a fish goes into the water at a spot, as `Splashes.plopped`
#   angler.rippled.connect(...)            # a ring that wide, without any sound: `Splashes.ring`
#   angler.sprayed.connect(...)            # so many drops, so fast: `Splashes.spray`
#   angler.showed.connect(...)             # they hold up what they caught
#   angler.cast(Vector2(x, z))             # what the server says: `cast`, `bite`, `reel(catch)`, `release`, `stop`. With `already`
#                                          # and `carry`, they did that before they were seen for the first time.
#   # Every frame, after `animal.update`:
#   angler.update(seconds, has_no_paws, others)     # with everyone who is there, so that nobody gets a fish in the face
#
# For sounds: `phase`, `time`, `nibbles` and `bobber_at`.

# They're proud of what they caught. It's the same as the one of `reel`.
signal showed(caught: Dictionary)
# Something goes into or out of the water, as big as `size`, where 1 is an animal
signal splashed(at: Vector3, size: float)
signal rippled(at: Vector3, wide: float)
signal sprayed(at: Vector3, count: int, speed: float)

# How long each part takes, in seconds. `pull` lifts what's on the hook out of the water, and then they `carry` it around until
# they `toss` it back.
const SECONDS := {
	cast = 1.0, wait = INF, bite = Fish.BITE_TIME / 1000.0, reel = 0.4, pull = 0.75, carry = INF, toss = 0.35,
}
# When the bobber leaves the rod, and when it lands, in seconds after the cast began
const THROW_FROM := 0.42
const THROW_TO := 0.95
# How long something takes to fall back into the sea, and how fast it turns
const TOSS_SECONDS := 0.8
const TOSS_TURNS := 9.0
# How high things fly, in metres above a straight line
const ARC_CAST := 0.9
const ARC_PULL := 0.5
const ARC_TOSS := 0.6
const ARC_EMPTY := 0.5
const ARC_LINE := 0.4
# How long it takes to get the rod out and to put it away, and for a line that's still out to come back, in seconds
const DRAW_OUT := 0.6
const DRAW_AWAY := 0.6
const DRAW_LINE := 0.28
# It grows out of the paw and slides out, and back again, as nobody reaches behind their back for it. The paw lets go of it once it's
# only this far out, and goes down with what's left of it.
const LETS_GO := 0.65
# How long someone is proud of a new catch, in seconds
const PROUD := 2.6
# Seconds between two little nibbles, at least and at most
const NIBBLES := Vector2(1.6, 4.0)
# A nibble is two tugs, the second one weaker: when each begins and ends in seconds, and how strong it is
const TUGS: Array[Vector3] = [Vector3(0.0, 0.2, 1.0), Vector3(0.26, 0.46, 0.6)]
# How far a nibble pulls the bobber down, in metres
const DIP := 0.075
# How the rod springs back after a pull: swings a second, how quickly it calms down, and in which steps, in seconds, or it would
# never do that with only a few pictures a second
const SWINGS := 3.4 * TAU
const CALMS := 9.0
const SPRING_STEP := 0.008
# As fast as it has to be to get as far as a pull should bend it
const PULL_SPEED := 1.45
# How far something bends the rod at once, where 1 is as far as a bite. A line that goes slack lets it jump up.
const PULL_LANDS := -0.45
const PULL_TUG := 0.4
const PULL_BITE := 1.0
const PULL_THRASH := 0.5
const PULL_SLACK := -0.6
# Seconds between two pulls of something that bites
const THRASHES := Vector2(0.16, 0.36)
# What a pull does to the rod, in radians
const PULLED_UP := 0.2
const PULLED_BEND := 0.2
# The bobber dives when it lands and comes back up: how deep in metres, bobs a second, how quickly it calms down, and when it has
const DIVE_DEEP := 0.16
const DIVE_BOBS := 1.9 * TAU
const DIVE_CALMS := 3.2
const DIVE_ENDS := 3.0
# In metres, with so many stiff pieces that it bends in a curve. Every few of them make up one that slides out.
# The same numbers as in game/doing/held.gdshaderinc.
const ROD_LENGTH := 1.15
const ROD_PARTS := 9
const ROD_PER_SLIDE := 3
# Where the rod is held, seen from the chest, in metres: with both paws, or off to the side with one
const GRIP_BOTH := Vector3(-0.02, 0.05, 0.25)
const GRIP_ONE := Vector3(-0.25, 0.04, 0.15)
const LEFT_ON_ROD := Vector3(0.02, 0.01, 0.2)
const RIGHT_ON_ROD := Vector3(-0.04, 0.07, 0.28)
# How it's held up with a catch on it: up, over and bent, as in `_rod_at`. The first one is the usual one, and the others are for whoever has
# someone right beside them: straight ahead, and back over the shoulder. How quickly it goes there.
const CARRIES: Array[Vector3] = [Vector3(0.95, 0.52, 0.12), Vector3(0.8, 0.0, 0.12), Vector3(2.2, 0.5, 0.12)]
const CARRIES_TURNS := 3.5
# From the middle of a catch to where the hook is, for one that's one long
const HOOK := 0.46
# How far below the tip a line without anything on it ends, in metres
const SHORT_LINE := 0.16
const LINE_POINTS := 14
# How far the line hangs down in the middle once it's out, in metres
const LINE_SAGS := 0.3
# Something flat isn't drawn
const LEAST_SAG := 0.001

static var _line_mesh: ArrayMesh
static var _line_paint: ShaderMaterial
static var _bobber_paint: ShaderMaterial

# What someone with a rod is up to, or nothing: one of `SECONDS`
var phase := &""
# Seconds since that began
var time := 0.0
# Where the line is in the water
var spot := Vector3.ZERO
var caught := {}
# How many times something nibbled
var nibbles := 0
# Whether there's nothing of it left to see
var is_idle: bool:
	get: return not phase and _drawn == 0.0 and _returning < 0.0 and not _thrown
# Whether there's a line in the water, or on its way there
var is_fishing: bool:
	get: return phase == &"cast" or phase == &"wait" or phase == &"bite"
# What it caught, hanging on the line, or null if there's nothing
var carried: Node3D:
	get: return _prize if phase == &"carry" else null
var bobber_at: Vector3:
	get: return _bobber.position

var _animal: Animal
var _doing := Fishing.new()
var _rod: MeshInstance3D
var _rod_paint: ShaderMaterial
var _line := MeshInstance3D.new()
var _bobber: MeshInstance3D
var _prize: Prize
# On their way back into the sea
var _thrown: Array[Thrown] = []
var _next_nibble := 0.0
# Seconds since the last nibble, and since the bobber landed
var _nibble := 1.0
var _landed := INF
# How far the rod is bent by whatever pulls on it, how fast that changes, and when the next pull of a bite comes
var _pulled := 0.0
var _pulling := 0.0
var _next_thrash := 0.0
var _from := Vector3.ZERO
# Where the hook hangs
var _hook := Vector3.ZERO
var _swing := Pendulum.new()
# How the rod is held: how far up, how far over to the right, and how bent it is, all in radians
var _held := Vector3.ZERO
var _grip := GRIP_BOTH
# The same for a catch, on its way to one of `CARRIES`
var _carried := CARRIES[0]
var _room := RoomBeside.new()
var _people: Array[Animal] = []
# How far it's bent right now, and how far its last two pieces have slid out, from 0 to 1
var _bend := 0.0
var _slid := Vector2.ONE
# How far the rod is out, from 0 for not at all to 1 for all of it
var _drawn := 0.0
# Seconds since its owner let go of a line that was still out, or below 0
var _returning := -1.0


class Thrown:
	var prize: Prize
	var from: Vector3
	var to: Vector3
	var time := 0.0


func _init(animal: Animal) -> void:
	_animal = animal
	var tools := HeldShapes.open("tools")
	if not _line_mesh: _make_shared(tools)
	_rod_paint = HeldShapes.paint(tools.colors_of("rod"), HeldShapes.USUAL_LINE, preload("res://game/doing/rod.gdshader"))
	_rod = HeldShapes.node(tools.meshes.rod, _rod_paint)
	_bobber = HeldShapes.node(tools.meshes.bobber, _bobber_paint)
	_line.mesh = _line_mesh
	_line.material_override = _line_paint
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: MeshInstance3D in [_rod, _line, _bobber]:
		part.visible = false
		add_child(part)


static func _make_shared(tools: HeldShapes) -> void:
	var corners := PackedVector3Array()
	for i in LINE_POINTS:
		var part := i / (LINE_POINTS - 1.0)
		corners.append(Vector3(part, 1.0, 0.0))
		corners.append(Vector3(part, -1.0, 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	_line_mesh = ArrayMesh.new()
	_line_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	_line_mesh.custom_aabb = AABB(Vector3(0.0, -1.0, -1.0), Vector3(1.0, 2.0, 2.0))
	_line_paint = ShaderMaterial.new()
	_line_paint.shader = preload("res://game/doing/fishing_line.gdshader")
	_bobber_paint = HeldShapes.paint(tools.colors_of("bobber"), HeldShapes.USUAL_LINE)


# Throws the line out, or has it in the water already
func cast(at: Vector2, already := false) -> void:
	stop()
	spot = Vector3(at.x, 0.0, at.y)
	if already: _drawn = 1.0
	_landed = INF
	_start(&"wait" if already else &"cast")


func bite() -> void:
	if phase != &"wait" and phase != &"cast": return
	_start(&"bite")
	_next_thrash = THRASHES.y
	_pull(PULL_BITE)
	splashed.emit(spot, 0.35)


# Reels it in, with { kind, size, style } on it, or with nothing
func reel(with := {}) -> void:
	if not is_fishing: return
	caught = with
	_start(&"reel")


# Has something on its rod already
func carry(with: Dictionary) -> void:
	stop()
	caught = with
	_add_prize()
	_start(&"carry")
	_drawn = 1.0
	time = PROUD
	_swing.reset()


# Throws back what it caught, to a spot in the sea
func release(at: Vector2) -> void:
	if not _prize: return
	spot = Vector3(at.x, 0.0, at.y)
	var one := Thrown.new()
	one.prize = _prize
	one.from = _prize.position
	one.to = spot
	_thrown.append(one)
	_prize.visible = true
	_prize = null
	caught = {}
	_start(&"toss")


# Ends whatever it was, and puts the rod away
func stop() -> void:
	if is_fishing and _bobber.visible:
		_returning = 0.0
		_from = _bobber.position
	if _prize: _prize.queue_free()
	_prize = null
	caught = {}
	phase = &""


func _add_prize() -> void:
	_prize = Prize.new(caught)
	_prize.visible = false
	add_child(_prize)


# Something bends the rod all at once, and it springs back
func _pull(strength: float) -> void: _pulling += strength * SWINGS * PULL_SPEED


func _spring(seconds: float) -> void:
	var steps := ceili(seconds / SPRING_STEP)
	var step := minf(seconds, 0.1) / steps
	for i in steps:
		_pulling -= (SWINGS * SWINGS * _pulled + 2.0 * CALMS * _pulling) * step
		_pulled += _pulling * step


func _start(next: StringName) -> void:
	phase = next
	_returning = -1.0
	time = 0.0
	_nibble = 1.0
	_next_nibble = _pick(NIBBLES, 0.0)
	_from = _bobber.position


# How long until something tugs again, in seconds: the same on every screen, as it depends on where the bobber is
func _pick(least_most: Vector2, at: float) -> float:
	return lerpf(least_most.x, least_most.y, Rounds.chance_of(["%.1f" % spot.x, "%.1f" % spot.z, roundi(at)]))


# After the animal has moved. It's put away while there's no paw left for the rod.
func update(seconds: float, has_no_paws := false, others: Array[Animal] = []) -> void:
	_people = others
	_fall_back(seconds)
	if phase == &"" and _drawn == 0.0 and _returning < 0.0:
		_animal.fishing = null
		return
	if seconds > 0.0: _spring(seconds)
	var now := phase
	var out := now != &"" and not has_no_paws
	if _returning >= 0.0:
		_returning += seconds
		if _returning > DRAW_LINE: _returning = -1.0
	if out: _drawn = minf(1.0, _drawn + seconds / DRAW_OUT)
	elif _returning < 0.0: _drawn = maxf(0.0, _drawn - seconds / DRAW_AWAY)
	# Nobody casts before they have it in their paws
	if now != &"cast" or _drawn == 1.0: time += seconds
	if now and time > SECONDS[now]: _finish(now)
	_landed += seconds
	_show(seconds, out)


func _finish(done: StringName) -> void:
	if done == &"bite": _pull(PULL_SLACK)
	if done == &"cast" or done == &"bite": _start(&"wait")
	elif done == &"reel" and caught:
		_start(&"pull")
		_add_prize()
		splashed.emit(spot, 0.7)
	elif done == &"pull" and caught:
		_start(&"carry")
		showed.emit(caught)
	else: stop()


func _show(seconds: float, out: bool) -> void:
	var is_seen := _animal.is_visible_in_tree()
	var is_ready := out and _drawn == 1.0
	var is_back := _returning >= 0.0
	_rod.visible = is_seen and _drawn > 0.12
	_line.visible = is_seen and ((_drawn > 0.12 and _prize) or (is_ready and phase != &"toss") or is_back)
	_bobber.visible = is_seen and ((is_ready and (is_fishing or phase == &"reel")) or is_back)
	_animal.fishing = null
	if _prize: _prize.visible = _rod.visible and _drawn > 0.15
	if _drawn == 0.0: return
	_hold_rod(seconds)
	var tip := _tip()
	var short := tip + Vector3.DOWN * SHORT_LINE

	if is_back:
		_bobber.position = _fly(_from, short, Poses.smooth(0.0, DRAW_LINE, _returning), ARC_LINE)
		_hang_line(tip, _bobber.position)
	elif not is_ready and not _prize: return
	elif phase == &"cast":
		var part := clampf((time - THROW_FROM) / (THROW_TO - THROW_FROM), 0.0, 1.0)
		if part == 0.0: _from = short
		_bobber.position = _fly(_from, spot, part, ARC_CAST)
		if part < 1.0: _landed = INF
		elif _landed == INF:
			_landed = 0.0
			_pull(PULL_LANDS)
			rippled.emit(spot, 0.65)
			rippled.emit(spot, 0.35)
			sprayed.emit(spot, 16, 2.3)
		_bobber.position.y += _dive()
		_hang_line(tip, _bobber.position, part * LINE_SAGS * 0.5)
	elif phase == &"wait": _wait(seconds, tip)
	elif phase == &"bite": _fight(seconds, tip)
	elif phase == &"reel":
		# Nothing on it, so it comes flying
		if not caught: _bobber.position = _fly(_from, short, Poses.smooth(0.05, SECONDS.reel, time), ARC_EMPTY)
		_hang_line(tip, _bobber.position)
	elif _prize:
		var reach := _hangs_by()
		if phase == &"pull":
			_hook = _fly(spot, tip + Vector3.DOWN * reach, Poses.smooth(0.0, SECONDS.pull, time), ARC_PULL)
			_swing.reset()
		else: _hook = _swing.update(tip, reach, seconds)
		_hang(tip)
		_hang_line(tip, _hook)


func _wait(seconds: float, tip: Vector3) -> void:
	_nibble += seconds
	if time > _next_nibble:
		_next_nibble = time + _pick(NIBBLES, time)
		_nibble = 0.0
		nibbles += 1
	var dip := 0.0
	for tug in TUGS:
		dip += Poses.during(tug.x, tug.y, _nibble) * tug.z
		if _nibble < tug.x or _nibble - seconds >= tug.x: continue
		_pull(PULL_TUG * tug.z)
		rippled.emit(spot, 0.42 * tug.z)
		sprayed.emit(spot, 4, 1.1)
	_bobber.position = Vector3(spot.x, sin(time * 2.3) * 0.008 - dip * DIP + _dive(), spot.z)
	_bobber.rotation = Vector3(sin(time * 1.7) * 0.12, 0.0, sin(time * 1.3) * 0.12)
	# Whatever pulls on it pulls it straight
	_hang_line(tip, _bobber.position, LINE_SAGS * (1.0 - dip * 0.8))


func _fight(seconds: float, tip: Vector3) -> void:
	if time > _next_thrash:
		_next_thrash = time + _pick(THRASHES, time)
		_pull(PULL_THRASH * randf_range(0.6, 1.4))
	# Down at once, and then it fights
	var deep := 0.07 + absf(sin(time * 9.0)) * 0.06 + Poses.during(0.0, 0.45, time) * 0.16
	var at := spot + Vector3(sin(time * 13.0) * 0.09, 0.0, sin(time * 17.0) * 0.09)
	_bobber.position = at + Vector3.DOWN * deep
	if randf() < seconds * 9.0:
		rippled.emit(at, 0.35)
		sprayed.emit(at, 3, 1.5)
	_hang_line(tip, _bobber.position)


# How far the bobber is above or below the water after it landed, in metres
func _dive() -> float:
	if _landed > DIVE_ENDS: return 0.0
	return -DIVE_DEEP * sin(_landed * DIVE_BOBS) * exp(-DIVE_CALMS * _landed)


# How the rod is held: up, over and bent, all in radians
func _rod_at() -> Vector3:
	match phase:
		&"cast":
			var back := Poses.smooth(0.0, 0.28, time) * (1.0 - Poses.smooth(0.32, 0.45, time))
			var ahead := Poses.during(0.34, 1.0, time)
			return Vector3(0.62 + back * 1.15 - ahead * 0.5, 0.1 + back * 0.5, 0.03 + ahead * 0.12 - back * 0.12)
		&"bite": return Vector3(0.55 + sin(time * 31.0) * 0.04, 0.1, 0.24 + sin(time * 37.0) * 0.06)
		&"reel":
			# Past its face
			var pull := Poses.smooth(0.0, SECONDS.reel, time)
			return Vector3(0.55 + pull * 0.65, 0.1 + pull * 0.42, 0.24 + Poses.during(0.0, SECONDS.reel, time) * 0.12 - pull * 0.16)
		&"pull":
			var part := Poses.smooth(0.25, SECONDS.pull, time)
			return Vector3(1.2 - part * 0.25, 0.52, 0.16 - part * 0.04)
		&"carry": return _carried
		&"toss":
			var swing := Poses.during(0.0, SECONDS.toss, time)
			return Vector3(0.95 - swing * 0.6, 0.52 - swing * 0.3, 0.12 - swing * 0.1)
	return Vector3(0.62 + sin(time * 1.2) * 0.03, 0.1, 0.03)


# The rod in its owner's paws
func _hold_rod(seconds: float) -> void:
	# The other paw may have a lantern in it
	var one := _animal.has_lamp or phase == &"carry" or phase == &"toss" or (phase == &"pull" and time > SECONDS.pull / 2.0)
	if phase == &"carry":
		_room.look(seconds, _animal, _people, CARRIES.size(), _spots_with)
		_carried = _carried.lerp(CARRIES[_room.way], 1.0 - exp(-CARRIES_TURNS * seconds))
	elif phase != &"toss": _carried = CARRIES[0]
	if phase:
		# Everything moves on from where it was, or starts there
		var starts := phase == &"cast" and time < 0.1
		var ease := 1.0 if starts else 1.0 - exp(-(12.0 if phase == &"pull" or one else 30.0) * seconds)
		_grip = _grip.lerp(GRIP_ONE if one else GRIP_BOTH, ease)
		_held = _held.lerp(_rod_at(), ease)
	var at := _grip
	var both := not one and _drawn > 0.8 and phase != &""
	# Above a swim ring, if there's one around its owner
	var lift := Vector3.UP * (maxf(_animal.over_ring(LEFT_ON_ROD), _animal.over_ring(RIGHT_ON_ROD)) if both else _animal.over_ring(at))
	at += lift
	# It whips past where it's going to be
	var whip := Poses.during(0.6, 1.0, _drawn) if phase else 0.0
	var turn := Basis(Vector3.BACK, _held.y) * Basis(Vector3.RIGHT, -_held.x + whip * 0.3 + _pulled * PULLED_UP)
	var size := maxf(Poses.smooth(0.05, 0.6, _drawn), 0.01)
	# In the paw, wherever that is on its way up or down
	var place := _animal.chest_place() * Transform3D(turn * size, at)
	place.origin = place.origin.lerp(_animal.paw_spot(false), 1.0 - Poses.smooth(LETS_GO, 1.0, _drawn))
	_rod.global_transform = place
	_bend = _held.z + _pulled * PULLED_BEND - whip * 0.16
	_slid = Vector2(Poses.smooth(0.47, 0.67, _drawn), Poses.smooth(0.64, 0.84, _drawn))
	if _rod.visible:
		_rod_paint.set_shader_parameter(&"bend", _bend)
		_rod_paint.set_shader_parameter(&"slid", _slid)
	_doing.phase = phase
	_doing.time = time
	_doing.drawn = _drawn
	_doing.pulled = _pulled
	_doing.caught = caught
	_doing.has_left = both
	_doing.left = LEFT_ON_ROD + lift
	_doing.has_right = phase != &"" or _drawn > LETS_GO
	_doing.right = RIGHT_ON_ROD + lift if both else at
	_animal.fishing = _doing


# Where the rod and its catch would be with one of `CARRIES`, in the world
func _spots_with(way: int) -> PackedVector3Array:
	var chest := _animal.chest_place()
	var held := CARRIES[way]
	var turn := Basis(Vector3.BACK, held.y) * Basis(Vector3.RIGHT, -held.x)
	var from := chest * (GRIP_ONE + Vector3.UP * _animal.over_ring(GRIP_ONE))
	var spots := PackedVector3Array()
	for i in [4, 6, ROD_PARTS]:
		var on := _on_rod(i, held.z)
		spots.append(from + chest.basis * (turn * Vector3(0.0, on.x, on.y)))
	var mouth := spots[-1] + Vector3.DOWN * _hangs_by()
	for part: float in [0.0, 0.5, 1.0]: spots.append(mouth + Vector3.DOWN * _prize.length * part)
	return spots


# How long the line is with a catch on it, in metres: long ones hang on a shorter one, or they'd touch the ground
func _hangs_by() -> float: return maxf(SHORT_LINE, 0.62 - _prize.length * 0.6)


# Where the rod ends. The same as in `vertex()` of game/doing/held.gdshaderinc, for only that one spot.
func _tip() -> Vector3:
	var on := _on_rod(ROD_PARTS, _bend, _slid)
	return _rod.global_transform * Vector3(0.0, on.x, on.y)


# Where so many of its parts end, how far up and how far ahead
static func _on_rod(parts: int, bend: float, slid := Vector2.ONE) -> Vector2:
	var middle := Vector2.ZERO
	var turned := 0.0
	for i in range(1, parts + 1):
		var out_by := 1.0 if i < ROD_PER_SLIDE else (slid.x if i < ROD_PER_SLIDE * 2 else slid.y)
		if i == ROD_PARTS: out_by = 1.0
		middle += Vector2(-sin(turned), cos(turned)) * ROD_LENGTH / ROD_PARTS * out_by
		turned += bend * 6.0 * i / (ROD_PARTS * (ROD_PARTS - 1))
	return middle


# Hangs the catch on the hook, along the line, with its side to where its owner looks
func _hang(tip: Vector3) -> void:
	var kind: String = caught.kind
	var up := (tip - _hook).normalized()
	var turn := _animal.global_rotation.y + sin(time * 0.9) * 0.45
	var side := Vector3(sin(turn), 0.0, cos(turn))
	side = (side - up * side.dot(up)).normalized()
	var across := side.cross(up)
	# Fish hang on their mouths and boots on their toes, but a starfish on one of its arms
	var is_star := kind == "starfish"
	var way := Basis(-across, up, side) if is_star else Basis(up, across, side)
	if not is_star and kind != "boot" and kind != "blahaj":
		# It wriggles a lot at first, and now and then later on
		var lively := 1.0
		if phase != &"pull": lively = maxf(maxf(_swing.shaken, exp(-time * 0.9)), Poses.smooth(0.8, 1.0, sin(time * 0.7)) * 0.6)
		way = way.rotated(way.z, sin(time * 24.0) * 0.2 * lively)
	# What hangs on it comes along with the rod
	var size := maxf(Poses.smooth(0.15, 0.7, _drawn), 0.01)
	var hook := Vector3(0.0, HOOK, 0.0) if is_star else Vector3(HOOK, 0.0, 0.0)
	_prize.transform = Transform3D(way * _prize.length * size, _hook - way * hook * _prize.length)
	_prize.swing(_swing.swung)


# The line, from one spot to another, hanging down `sag` metres in the middle
func _hang_line(from: Vector3, to: Vector3, sag := 0.0) -> void:
	_line.transform = Transform3D(Basis(to - from, Vector3(0.0, maxf(sag, LEAST_SAG), 0.0), Vector3(LEAST_SAG, 0.0, LEAST_SAG)), from)


func _fall_back(seconds: float) -> void:
	for i in range(_thrown.size() - 1, -1, -1):
		var one := _thrown[i]
		one.time += seconds
		var part := minf(1.0, one.time / TOSS_SECONDS)
		one.prize.position = _fly(one.from, one.to, part, ARC_TOSS)
		one.prize.rotate_object_local(Vector3.BACK, seconds * TOSS_TURNS)
		if part < 1.0: continue
		splashed.emit(one.to, 0.55)
		one.prize.queue_free()
		_thrown.remove_at(i)


# Along a straight line, but `height` metres above it halfway
static func _fly(from: Vector3, to: Vector3, part: float, height: float) -> Vector3:
	return from.lerp(to, part) + Vector3.UP * height * 4.0 * part * (1.0 - part)
