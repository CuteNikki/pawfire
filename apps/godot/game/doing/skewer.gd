class_name Skewer
extends Node3D
# Someone's stick, and what's on it: Skewer in skewer.ts of Pawfire.
#
#   var skewer := Skewer.new(animal)       # for the player and for everyone else
#   world.add_child(skewer)                # not to the animal, as the sticks they drop stay where they are
#   skewer.take(snack)                     # what the server says: `take`, `get_from`, `give`, `eat`, `stop`. With `already`, they
#                                          # had it before they were seen for the first time.
#   DroppedStick.puddles = puddles         # on every island: what lies in them is drawn by the water
#   # Every frame, after `animal.update`. `now` is the server's clock, and `others` are all who are there.
#   skewer.update(seconds, now, has_no_paws, others)
#   skewer.stir(splashes)                  # what the sticks do to the water
#
# For sounds: `phase`, `stage`, `is_crisp`, `charred`, `bites`, `chews`, `sticks` and `stick_is_wet`.

# How long it takes to get a stick out and to put it away, in seconds
const DRAW_OUT := 0.55
const DRAW_AWAY := 0.55
# It grows in the paw and shrinks there, as nobody reaches behind their back for it. The paw lets go of it once it's only this far out,
# and goes down with what's left of it.
const LETS_GO := 0.65
# From the paw to the tip, how much of it sticks out behind the paw, and how thick it is, in metres
const STICK := 0.8
const BEHIND := 0.13
const THICK := 0.013
# Where the paw is for each, seen from the chest, in metres. The last one is only for those too far apart to meet.
const GRIP_ROAST := Vector3(-0.11, 0.03, 0.25)
const GRIP_HOLD := Vector3(-0.25, 0.03, 0.16)
const GRIP_GIVE := Vector3(-0.1, 0.03, 0.4)
# Where the paw is to eat something short, and something long: as far from the mouth as an arm gets, and low enough for the
# stick to stay below whoever sits there. It's this far behind the food, and holds it this far from the mouth, or up to this much
# further away from it between two bites, for everyone to see what's left, in metres. That goes up to the tip of the stick on
# the way to the next bite, this quickly, or the bare stick would end up in the head.
const EATS_SHORT := Vector3(-0.13, 0.27, 0.44)
const EATS_LONG := Vector3(-0.4, 0.12, 0.39)
const EATS_BEHIND := 0.085
const EATS_MOUTH := 0.015
const EATS_AWAY := 0.24
const EATS_UP := 14.0
# Which ways an empty stick may fly, seen from the chest, the best one first. It goes where nobody is: no spot of it, so far
# ahead of the paw, comes closer than this to anyone, or to a stick over a fire at these parts of the way there, in metres.
static var TOSS_WAYS: Array[Vector3] = [
	Vector3(-0.95, -0.05, 0.3).normalized(), Vector3(-0.72, -0.05, 0.7).normalized(),
	Vector3(-0.25, -0.05, 0.97).normalized(), Vector3(0.3, -0.05, 0.95).normalized(),
]
const TOSS_SPOTS: Array[float] = [0.25, 0.65, 1.05]
const TOSS_HELD: Array[float] = [0.4, 0.6, 0.8]
const TOSS_CLEAR := 0.6
# When a stick goes from one paw to the other, in seconds, and how long the other one waits for it at most. They meet a little
# above the middle between them, unless they are too far apart, in metres. The paws are that far apart on it. Whoever has it takes
# it in both paws first, and holds it out from then on, and whoever gets it does so with the paw on that side: the left one for
# someone further than this to the left, in radians.
const HANDS_AT := 0.8
const HANDS_WAIT := 0.5
const HANDS_ABOVE := 0.04
const HANDS_FAR := 1.7
const HANDS_APART := 0.1
const HANDS_ACROSS := 0.4
const HANDS_OUT := 0.3
# Where a stick is when it's in both paws, seen from the chest, and how it points: too far ahead to touch the face
const BOTH_AT := Vector3(0.0, 0.0, 0.45)
static var BOTH_WAY := Vector3(-0.05, 0.8, 0.6).normalized()
# How far the end of a stick stays above the ground while someone eats from it, in metres
const ABOVE_GROUND := 0.04
# How far food goes past the tip of the stick, in metres
const TIP := 0.015
# Which way the stick points while it's only held: up, away from its owner's face
static var HELD := Vector3(-0.3, 0.76, 0.58).normalized()
# The same for whoever has someone right beside them, who would have the food in their face: further out, over to the other side, and back
# over the shoulder. How quickly it turns there, and which spots of the stick have to have room, in metres from the paw.
static var HELD_WAYS: Array[Vector3] = [HELD, Vector3(-0.57, 0.82, 0.1).normalized(), Vector3(0.22, 0.77, 0.6).normalized(), Vector3(-0.45, 0.71, -0.54).normalized()]
const HELD_TURNS := 6.0
const HELD_SPOTS: Array[float] = [0.45, 0.62, 0.78]
# From when to when it grows on the way out, and until when nothing is left of how they held the last one
const GROWS_FROM := 0.05
const COMES_WHOLE := 0.7
const COMES_ANEW := 0.2
# Where food is best over the fire: this far from its middle and this high above the ground, in metres
const FIRE_AWAY := 0.2
const FIRE_HIGH := 0.5
# Where a mouth is on a head, as a direction from its middle
static var MOUTH := Vector3(0.0, -0.36, 0.93).normalized()
# When it's bitten into, in seconds, how long the food takes to the mouth, and until it's away from there again
const BITES: Array[float] = [0.7, 2.2, 3.7]
const COMES := 0.4
const GOES := 0.45
# When the empty stick is lowered and dropped, and when all of it is over
const LOWERED := 3.85
const EATEN := 4.2
const EATING := 5.5
# When the jaw closes after each bite
const CLOSES: Array[float] = [1.0, 1.22, 1.44, 2.5, 2.72, 2.94, 4.0, 4.22, 4.44]
# When everything has been swallowed
const DONE := 4.56
# How big the flames on something that burns are, next to those of a campfire, how far below its middle they begin, and how
# quickly they get there
const FLAME := 0.24
const FLAME_BELOW := 0.03
const CATCHES_FIRE := 2.0

static var _stick_paint: ShaderMaterial

# What someone does with food on a stick, or nothing: &"roast", &"hold", &"eat", &"give" it to someone else, who will &"get" it
var phase := &""
# Seconds since that began
var time := 0.0
# How it is by now: one of `Cooking.STAGES`
var stage := &"raw"
# How many bits of it have fried so far
var fried := 0
# How many sticks have hit the ground so far, and whether the last one landed in water
var sticks := 0
var stick_is_wet := false
# Who gave them what they have, or got what they had, if anyone
var bond: Skewer
var bond_gave := false
# Where the food is, in the world
var at := Vector3.ZERO
# Whether there's nothing of it left to see
var is_idle: bool:
	get: return not phase and _drawn == 0.0 and not _morsel and not _dropped
# Something to take off the fire or to eat, or null
var food: Node3D:
	get: return _morsel if (phase == &"roast" or phase == &"hold") and _drawn == 1.0 else null
# What it is that they could offer someone, or {}
var offers: Dictionary:
	get: return _snack if phase == &"hold" else {}
# How many times it has been bitten into, and how many times it has been chewed since then
var bites: int:
	get: return _count(BITES)
var chews: int:
	get: return _count(CLOSES)
# Whether it crunches. Everything has a crust once it's dark.
var is_crisp: bool:
	get: return stage == &"dark" or stage == &"burning" or _is("corn") or (_is("bread") and stage == &"golden")
# Whether it's on fire
var charred: bool:
	get: return _burned > 0.0

# Whether it's on its way out of someone's face, or back
var makes_room: bool:
	get: return phase == &"hold" and _held.distance_squared_to(HELD_WAYS[_room.way]) > 0.0001

var _animal: Animal
var _doing := Snacking.new()
var _stick: MeshInstance3D
var _morsel: Morsel
var _flames: Flames
var _snack := {}
var _dropped: Array[DroppedStick] = []
# How far it's out, from 0 for not at all to 1 for all of it
var _drawn := 0.0
var _grip := GRIP_HOLD
# Which way it points, seen from the chest, and how much of it is behind the paw
var _aim := HELD
var _slid := 0.0
# How far what's left of the food has gone up to the tip, in metres
var _up := 0.0
# Which way it points while it's only held, on its way to one of `HELD_WAYS`
var _held := HELD
var _room := RoomBeside.new()
# Where the paw is on it, in the world
var _place := Transform3D.IDENTITY
# Who they hand it to, or who hands it to them
var _other: Skewer
# Which way the empty stick goes, once that's clear
var _toss := Vector3.ZERO
var _people: Array[Animal] = []
var _burned := 0.0


func _init(animal: Animal) -> void:
	_animal = animal
	var tools := HeldShapes.open("tools")
	if not _stick_paint: _stick_paint = HeldShapes.paint(tools.colors_of("stick"), HeldShapes.USUAL_LINE * HeldShapes.SMALL)
	_stick = HeldShapes.node(tools.meshes.stick, _stick_paint)
	_stick.visible = false
	add_child(_stick)


# Has { food, since, taken } on a stick from now on, or had it `already`
func take(snack: Dictionary, already := false) -> void:
	if not _snack or _snack.since != snack.since:
		_put(snack)
		bond = null
	_snack = snack
	_start(&"roast" if snack.taken == null else &"hold")
	if already: _drawn = 1.0


# Holds it out to someone, until they take it
func give(other: Skewer) -> void:
	if not phase: return
	_other = other
	bond = other
	bond_gave = true
	_start(&"give")


# Reaches out for what someone else holds out to them
func get_from(snack: Dictionary, other: Skewer) -> void:
	_put(snack)
	_snack = snack
	_other = other
	bond = other
	bond_gave = false
	_drawn = 0.0
	_start(&"get")


# Eats what's on it, if there's something
func eat() -> void: if phase: _start(&"eat")


# Puts the stick away, with whatever is on it
func stop() -> void: phase = &""


func _is(what: String) -> bool: return _snack and _snack.food is String and _snack.food == what


func _count(moments: Array[float]) -> int:
	if phase != &"eat": return 0
	var passed := 0
	for one in moments: if time >= one: passed += 1
	return passed


# How close the food is to the mouth, up to 1 for a bite
static func biting(when: float) -> float:
	var closest := 0.0
	for bite in BITES:
		closest = maxf(closest, Poses.smooth(bite - COMES, bite, when) * (1.0 - Poses.smooth(bite + 0.08, bite + GOES, when)))
	return closest


# How much of the stick may be bare where food was bitten off, when the food is up to so far `away` from the mouth
static func _bare_at(when: float, away: float) -> float:
	for bite in BITES:
		if when > bite - COMES and when < bite: return 0.0
		# Until then it's still being pulled out of the mouth
		if when >= bite and when < bite + GOES: return INF
	return away


func _put(snack: Dictionary) -> void:
	_drop_morsel()
	_up = 0.0
	_morsel = Morsel.new(snack.food)
	_stick.add_child(_morsel)


func _drop_morsel() -> void:
	if _morsel: _morsel.queue_free()
	_morsel = null
	_snack = {}


func _start(next: StringName) -> void:
	_toss = Vector3.ZERO
	phase = next
	time = 0.0


# After the animal has moved. `now` is the server's clock. It's put away while there's no paw left for it. `others` are all who
# are there, for empty sticks to fall where nobody is.
func update(seconds: float, now: float, has_no_paws := false, others: Array[Animal] = []) -> void:
	_people = others
	time += seconds
	if _dropped: _update_dropped(seconds)
	if not phase and _drawn == 0.0 and not _morsel:
		_animal.snacking = null
		return
	# What someone took a look at may be gone by now
	if _other and not is_instance_valid(_other): _other = null
	if bond and not is_instance_valid(bond): bond = null
	if phase == &"get" and not _take_over():
		_stick.visible = false
		var is_left := _takes_left()
		_grip = _meet(HANDS_APART)
		_tell(&"get")
		_doing.has_left = is_left
		_doing.has_right = not is_left
		_doing.left = _grip
		_doing.right = _grip
		return
	# Whoever it was for isn't there anymore
	if phase == &"give" and time > HANDS_AT + HANDS_WAIT: stop()
	if phase == &"eat" and time > EATING: stop()
	var is_eaten := phase == &"eat" and time > EATEN
	if is_eaten and _drawn > 0.0: _drop()
	var out := phase and not has_no_paws and not is_eaten
	_drawn = clampf(_drawn + (seconds / DRAW_OUT if out else -seconds / DRAW_AWAY), 0.0, 1.0)
	_stick.visible = _drawn > 0.1 and _animal.is_visible_in_tree()
	_animal.snacking = null
	if _drawn == 0.0:
		if not phase: _drop_morsel()
		_burn(0.0)
		# Still chewing
		if phase == &"eat":
			_tell(&"eat")
			_doing.has_left = false
			_doing.has_right = false
		return
	if _snack and phase != &"eat":
		var done := Cooking.doneness(_snack, now)
		stage = StringName(Cooking.stage_at(done))
		fried = Cooking.fried_at(done)
		_morsel.brown(done)
	_hold(seconds)
	if phase == &"roast" and _drawn == 1.0 and DroppedStick.lying: DroppedStick.clear_under(_place.origin, at)
	var is_on_fire := stage == &"burning" and phase == &"roast"
	_burn(clampf(_burned + (seconds if is_on_fire else -seconds) * CATCHES_FIRE, 0.0, 1.0))


func _tell(what: StringName) -> void:
	_doing.tell(what, time, stage)
	_animal.snacking = _doing


# The paw on the side of whoever hands it something, unless there's a lamp in it
func _takes_left() -> bool:
	return _other != null and not _animal.has_lamp and _animal.way_to(_other._animal.position) > HANDS_ACROSS


# Where the two of them meet, seen from the chest, or how it's held if they are too far apart for that
func _meet(higher := 0.0) -> Vector3:
	if not _other: return GRIP_GIVE
	var chest := _animal.chest_place()
	var theirs := _other._animal.chest_place().origin
	if chest.origin.distance_to(theirs) > HANDS_FAR: return GRIP_GIVE
	# Sticks don't float, so whoever holds it does so for as long as the other one can't get there
	var to := chest.affine_inverse() * (chest.origin.lerp(theirs, 0.5) + Vector3.UP * (HANDS_ABOVE + higher))
	if phase == &"get": return (_animal.left_arm if _takes_left() else _animal.right_arm).within_reach(to)
	if not _animal.has_lamp: to = _animal.left_arm.within_reach(to)
	return _animal.right_arm.within_reach(to)


# Gets it from the other paw once both are there. Returns whether they have it now.
func _take_over() -> bool:
	var is_held_out := _other and _other.phase == &"give" and _other.time >= HANDS_AT
	if time < HANDS_AT or (not is_held_out and time < HANDS_AT + HANDS_WAIT): return false
	if is_held_out:
		# Right where it is, and from there it comes closer
		var from_world := _animal.chest_place().affine_inverse()
		_aim = (from_world.basis * _other._place.basis.z).normalized()
		_slid = _other._slid + HANDS_APART
		_grip = from_world * _other._place.origin + _aim * HANDS_APART
		stage = _other.stage
		_other._let_go()
	if _takes_left(): _animal.right_arm.holds_at = _animal.left_arm.holds_at
	_other = null
	_drawn = 1.0
	_start(&"hold")
	return true


# Somebody else has it now
func _let_go() -> void:
	phase = &""
	_other = null
	_drawn = 0.0
	_stick.visible = false
	_drop_morsel()


# There's nothing left on it
func _drop() -> void:
	var tools := HeldShapes.open("tools")
	var stick := DroppedStick.new(tools.meshes.stick, tools.colors_of("stick"), _stick.global_transform, -BEHIND, STICK, THICK)
	_dropped.append(stick)
	add_child(stick)
	_drawn = 0.0
	_stick.visible = false


func _update_dropped(seconds: float) -> void:
	for stick in _dropped:
		var was_down := stick.is_down
		stick.update(seconds)
		if stick.is_down and not was_down:
			sticks += 1
			stick_is_wet = stick.is_wet
	if not _dropped[0].is_gone: return
	_dropped[0].queue_free()
	_dropped.remove_at(0)


# What the sticks it dropped do to the water they lie in
func stir(splashes: Splashes) -> void: for stick in _dropped: stick.stir(splashes)


# Where the paw lets go of it for one of those ways
static func _let_go_at(way: Vector3) -> Vector3: return Vector3(way.x * 0.17 - 0.2, -0.02, way.z * 0.25 + 0.2)


# The first way for an empty stick on which nobody is or holds something, or the one with the most room
func _free_way() -> Vector3:
	var own := _animal.position
	var fire := Here.fire_near(own.x, own.z)
	var taken: Array[Vector2] = [Vector2(fire.x, fire.z)]
	# Whoever has just eaten may well take the next one
	for one in _people:
		var there := Vector2(one.position.x, one.position.z)
		if one != _animal: taken.append(there)
		var doing := one.snacking as Snacking
		if one != _animal and not (doing and doing.phase == &"roast"): continue
		var theirs := Here.fire_near(there.x, there.y)
		for part in TOSS_HELD: taken.append(there.lerp(Vector2(theirs.x, theirs.z), part))
	var chest := _animal.chest_place()
	var best := TOSS_WAYS[0]
	var most := -1.0
	for way in TOSS_WAYS:
		var room := INF
		for ahead in TOSS_SPOTS:
			var spot := chest * (_let_go_at(way) + way * ahead)
			for one in taken: room = minf(room, one.distance_to(Vector2(spot.x, spot.z)))
		if room > TOSS_CLEAR: return way
		if room > most:
			most = room
			best = way
	return best


func _hold(seconds: float) -> void:
	# Wherever it was the last time, it starts anew
	var ease := 1.0 if _drawn < COMES_ANEW and phase else 1.0 - exp(-13.0 * seconds)
	var chest := _animal.chest_place()
	var now := phase if phase else &"hold"
	if now == &"eat" and time > LOWERED and not _toss: _toss = _free_way()
	var target := HELD
	var spot := GRIP_HOLD
	var slid := 0.0
	if _toss:
		spot = _let_go_at(_toss)
		target = _toss
	elif now == &"give":
		var is_close := time < HANDS_OUT
		spot = BOTH_AT if is_close else _meet()
		# Straight up, so that both hold it in the same way
		target = BOTH_WAY if is_close else (chest.basis.inverse() * Vector3.UP).normalized()
	elif now == &"roast": spot = GRIP_ROAST
	elif now == &"eat": spot = _eating_grip(chest)
	else:
		_room.look(seconds, _animal, _people, HELD_WAYS.size(), _spots_with)
		_held = _held.lerp(HELD_WAYS[_room.way], 1.0 - exp(-HELD_TURNS * seconds)).normalized()
		target = _held
	_grip = _grip.lerp(spot, ease)
	if now == &"roast":
		var feet := _animal.global_position
		var fire := Here.fire_near(feet.x, feet.z)
		var middle := Vector3(fire.x, 0.0, fire.z)
		var over := middle + (Vector3(feet.x, 0.0, feet.z) - middle).normalized() * FIRE_AWAY
		over.y = Here.land.terrain_height(over.x, over.z) + FIRE_HIGH + sin(time * 1.3) * 0.02
		target = (chest.affine_inverse() * over - _grip).normalized()
	elif now == &"eat" and not _toss:
		# The end of what's left of it goes to the mouth, a little closer for every bite
		var left := _morsel.length * Morsel.left_after(bites)
		var eaten := _morsel.length - left
		target = chest.affine_inverse() * _animal.surface_of_head(MOUTH) - _grip
		var far := target.length()
		var away := clampf(far - left - EATS_MOUTH - EATS_BEHIND, 0.0, EATS_AWAY)
		var bare := eaten - _bare_at(time, away)
		if bare > _up: _up += (bare - _up) * (1.0 - exp(-EATS_UP * seconds))
		slid = STICK - eaten + _up - (far - away * (1.0 - biting(time)) - EATS_MOUTH)
		target /= far
	_aim = _aim.lerp(target, ease).normalized()
	_slid += (slid - _slid) * ease
	if now == &"eat": _slid = minf(_slid, _room_below(chest))
	_show(chest)
	_tell(now)


# Where the food would be with one of `HELD_WAYS`, in the world
func _spots_with(way: int) -> PackedVector3Array:
	var chest := _animal.chest_place()
	var spots := PackedVector3Array()
	for far in HELD_SPOTS: spots.append(chest * (GRIP_HOLD + Vector3.UP * _animal.over_ring(GRIP_HOLD) + HELD_WAYS[way] * far))
	return spots


# Where the paw is for what's left to eat: how far from the mouth it has to be to hold only the stick
func _eating_grip(chest: Transform3D) -> Vector3:
	var mouth := chest.affine_inverse() * _animal.surface_of_head(MOUTH)
	var room := _morsel.length * Morsel.left_after(bites) + EATS_MOUTH + EATS_BEHIND
	var near := mouth.distance_to(EATS_SHORT)
	var wanted := room + EATS_AWAY * (1.0 - biting(time)) - near
	return EATS_SHORT.lerp(EATS_LONG, clampf(wanted / (mouth.distance_to(EATS_LONG) - near), 0.0, 1.0))


# Puts it into the paw, wherever that is on its way up or down
func _show(chest: Transform3D) -> void:
	var paw := _grip
	# Above a swim ring, if there's one around its owner
	paw.y += _animal.over_ring(paw)
	var turn := Basis(Quaternion(Vector3.BACK, _aim))
	var size := maxf(Poses.smooth(GROWS_FROM, COMES_WHOLE, _drawn), 0.01)
	_place = chest * Transform3D(turn * size, paw)
	_place.origin = _place.origin.lerp(_animal.paw_spot(false), 1.0 - Poses.smooth(LETS_GO, 1.0, _drawn))
	_stick.global_transform = _place * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -_slid))
	if _morsel:
		var eaten := bites
		_morsel.bitten(eaten)
		var from := STICK - _morsel.length + TIP + _up
		_morsel.put_at(from)
		at = _stick.global_transform * Vector3(0.0, 0.0, from + _morsel.length * Morsel.left_after(eaten) / 2.0)
	# Both paws hold it to give it to someone, the left one below the right one
	_doing.has_right = phase != &"" or _drawn > LETS_GO
	_doing.right = paw
	_doing.has_left = phase == &"give" and not _animal.has_lamp
	_doing.left = paw - turn.z * HANDS_APART


# How much of the stick can be behind the paw without its end going into the ground
func _room_below(chest: Transform3D) -> float:
	var steep := (chest.basis * _aim).normalized().y
	if steep < 0.01: return STICK
	var high := (chest * _grip).y - _animal.global_position.y - ABOVE_GROUND
	return maxf(0.0, high / steep - BEHIND)


# `size` is how big the flames on it are, from 0 to 1
func _burn(size: float) -> void:
	if size == 0.0 and _burned == 0.0: return
	_burned = size
	if not _flames:
		_flames = Flames.new()
		add_child(_flames)
	_flames.visible = size > 0.0 and _stick.visible
	if not _flames.visible: return
	_flames.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * size * FLAME), at + Vector3.DOWN * FLAME_BELOW)
