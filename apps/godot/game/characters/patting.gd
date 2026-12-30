class_name Patting
extends RefCounted
## How a character pats someone: with which paw, where on that head it rests, and how far it steps closer for it. What bodies do then is in
## `Pats`, and what it does to the other one in `Patted`.

## A head this high is easy to reach. Lower ones need some bending down.
const EASY_REACH := 0.75
## How far ahead and how high up the shoulder of someone is who leans over for a pat, and how far their paw gets from there, in metres.
const LEANING := 0.2
const FROM := 0.5
const REACH := 0.26
## How far to its own side of someone's head a cat puts its paw. 0 is right on top.
const ASIDE := 0.9
## How long after it should let go of a head it can still go on because of being patted back, in seconds.
const NEARLY_DONE := 0.1
## For how long after it began it still finds out where that head is, in seconds.
const SETTLES := 0.3

## The spot in the world that it reaches for, while it pats someone.
var reach_for := Vector3(0, EASY_REACH, 1)
## Which paw it pats with, once that's known: 1 for the right one, -1 for the left one.
var side := 0
## Whether the other one bows for it.
var is_bowed_for := false
## Whether that one pats it as well.
var is_mutual := false
## How much longer than usual it does that, in seconds, as both let go together.
var longer := 0.0

var _one: Animal
## The way to the other one, in radians to its left, and where they were when it began, seen from here.
var _way := 0.0
var _began := Vector3.ZERO
## How far it steps towards them, how far it wants to, how much more because they bow to neither side, and how far it can, in metres.
var _steps := 0.0
var _steps_to := 0.0
var _closer := 0.0
var _room := 0.0
## The spot on that head that its paw rests on, as a direction from its middle, and what both wore when that was found.
var _on := Vector3.UP
var _hats := ""
## How far its shoulder goes ahead for it, from 0 to 1, and how much more it leans over, in radians.
var _further := 0.0
var _over := 0.0
## What its paw really reaches for, which never jumps, and where that was when it let go of a head, seen from where it stands.
var _reached_for := Vector3.ZERO
var _lets_go_at := Vector3.ZERO


func _init(one: Animal) -> void: _one = one


## Whatever it does next is something new.
func start_over() -> void:
	longer = 0.0
	side = 0


## Whether it's yet to find out how to do that.
func is_about_to() -> bool: return not side


## Whether they still can pat each other, or that one is about to be done.
func can_be_mutual(whom: Animal) -> bool: return _one.emote == &"pat" and whom.emote == &"pat" and not _lets_go() and not whom.patting._lets_go()
func _lets_go() -> bool: return _one.emote_seconds - longer > Poses.LETS_GO + NEARLY_DONE


## Reaches for the head of `whom`, in every frame of a pat. How that's done is made up once, when it begins: with at most so many metres to step
## closer for it. With `both`, that one pats it as well.
func reach_for_head(whom: Animal, both := false, room := Pats.STEPS) -> void:
	var angle := whom.way_to(_one.position)
	var sits := whom.emote == &"sit"
	var is_new := is_about_to()
	if is_new: _begin(whom, angle, both, room)
	# Whoever lies down in the middle of it is done with that, and so is whoever sits down instead of patting back
	elif is_bowed_for and (not whom.can_bow() or (is_mutual and sits)):
		_one.stop_looping()
		return
	var hats := "%s %s %s %s %s" % [whom.trunk.hat, _one.trunk.hat, whom.look.face, whom.look.glasses, _one.look.glasses]
	# Those who just arrived are seen getting there for a moment longer, and a new hat takes up other room
	if is_bowed_for and (_one.emote_seconds < SETTLES or (both and not is_mutual) or hats != _hats):
		_hats = hats
		# Nor does anyone go on through a snorkel that's put on
		if not is_new and not both and Pats.is_in_the_way(whom.look.face, angle, sits, whom.trunk.hat, _one.trunk.hat, whom.position.y - _one.position.y):
			_one.stop_looping()
			return
		is_mutual = both or (is_mutual and not is_new)
		_find_place(whom, angle, sits, is_new)
	_way = _one.way_to(whom.position)
	_closer = minf(Pats.bows_by(angle, sits), maxf(0.0, _room - _steps_to)) if whom.patted.is_between_two() else 0.0
	if both and whom.emote_seconds < Poses.LETS_GO: longer = maxf(longer, _one.emote_seconds - Poses.LETS_GO)
	# Of two who pat each other, the second one still has to turn around for it, and that paw doesn't go around with its head
	var on := _on.rotated(Vector3.UP, angle) if is_mutual else _on
	if whom.patted.is_between_two(): on = Pats.upright(on, angle, sits, 1.0 - whom.patted.aside)
	if is_bowed_for: reach_for = whom.head_place() * CharacterShapes.on_head(on, whom.trunk.hat)
	else: reach_for = _spot_on(whom)
	# Whoever walks off isn't followed by a paw
	if (whom.position - _one.position).distance_to(_began) > Pats.GONE: _one.stop_looping()


func _begin(whom: Animal, angle: float, both: bool, room: float) -> void:
	is_bowed_for = whom.can_bow()
	side = Pats.side_of(angle, _one.has_lamp) if is_bowed_for else (-1 if _one.way_to(whom.head_top()) > 0.0 and not _one.has_lamp else 1)
	# With the same paw for both, as those are on either side of them
	if both and whom.patting.side and not _one.has_lamp: side = whom.patting.side
	_room = room
	_began = whom.position - _one.position


## Where its paw goes on that head, and how far it steps closer for it.
func _find_place(whom: Animal, angle: float, sits: bool, is_new: bool) -> void:
	var hat := whom.trunk.hat
	var own_hat := _one.trunk.hat
	var far := Vector2(whom.position.x - _one.position.x, whom.position.z - _one.position.z).length()
	var higher := whom.position.y - _one.position.y
	var least := Pats.beside_rings(_one, whom)
	if is_mutual:
		# Both come half of the way
		_steps_to = (far - maxf(Pats.apart_from_each_other(hat, own_hat, higher, least), Pats.beside_glasses(_one, whom, higher))) / 2.0
		_over = Pats.over_rings(least)
		_on = Pats.spot_on_each_other(side < 0, hat, own_hat, higher, least)
	else:
		_steps_to = far - maxf(least, Pats.apart(angle, sits, hat, own_hat, higher))
		_over = 0.0
		_on = Pats.spot_on(angle, sits, hat, own_hat, higher)
	_steps_to = clampf(_steps_to, -Pats.STEPS, minf(_room, Pats.STEPS))
	if is_new:
		_steps = _steps_to
		_further = Pats.further(angle, sits, hat, own_hat, higher)


## Where its paw goes on someone who lies there: on top of their head if that's low enough, and otherwise as far up on its side as an arm gets,
## which is never longer than an arm.
func _spot_on(whom: Animal) -> Vector3:
	var from := _one.position
	var head := whom.head_place()
	var way := from - head.origin
	way.y = 0.0
	way = (way.normalized() * ASIDE + Vector3.UP).normalized()
	var spot := head * CharacterShapes.on_head(head.basis.orthonormalized().transposed() * way, whom.trunk.hat)
	var place := head.orthonormalized()
	var top := place.affine_inverse() * spot
	var shoulder := place.affine_inverse() * (from + (place.origin - from).slide(Vector3.UP).normalized() * LEANING + Vector3.UP * FROM)
	return place * CharacterShapes.on_head(whom.trunk.on_head_in_reach(Transform3D.IDENTITY, shoulder, top.normalized(), REACH).normalized(), whom.trunk.hat)


## Leans over for it, as if it was done with the right paw. Changes the pose.
func play(pose: Joints, seconds: float) -> void:
	if longer: pose.right_reach = Poses.reach_at(_one.emote_seconds - longer)
	_steps = move_toward(_steps, _steps_to + _closer, Pats.STEPS_AT * seconds)
	if is_bowed_for:
		Pats.give(pose, _way * (side if side else 1), pose.right_reach, _steps, _further, _over)
		return
	# Down to those who lie there
	var down := clampf(EASY_REACH - (reach_for.y - _one.position.y), 0.0, 0.5)
	pose.sway += down * 0.9 * pose.right_reach
	pose.chest_sway += down * 1.1 * pose.right_reach
	pose.tilt += down * 0.6 * pose.right_reach


## No paw reaches for anything, and the next time it goes straight there.
func rest() -> void: _reached_for = reach_for


## Puts the paws that reach out where they reach for.
func put_paws(seconds: float) -> void:
	if _one.emote == &"pat":
		_reached_for = _reached_for.move_toward(reach_for, Pats.PAW_SPEED * seconds)
		_lets_go_at = _one.global_transform.affine_inverse() * _reached_for
	# Whoever leaves takes its paw along, and doesn't keep it where that head was
	else: _reached_for = _one.global_transform * _lets_go_at
	var pose := _one.pose
	var beside := Vector3(cos(_one.rotation.y) * pose.reach_side, pose.reach_up, -sin(_one.rotation.y) * pose.reach_side)
	var spot := _one.chest_place().affine_inverse() * (_reached_for + beside)
	if pose.left_reach >= 0.01: _one.left_arm.put(pose.left_reach, spot)
	if pose.right_reach >= 0.01: _one.right_arm.put(pose.right_reach, spot)
