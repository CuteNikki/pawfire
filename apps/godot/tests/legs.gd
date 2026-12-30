extends "res://tests/checks.gd"
# Whether feet stand where they should, whatever a leg does: on the ground and not in it, on their toes, on their heels, with the body above
# them going up and down or leaning, and a mirror having it the other way around

const JOINTS := 4
# The joint of the left foot in the shapes, which has others than the skeleton
const LEFT_FOOT := 22
# How far a foot may be in the ground or above it, and how much one that stands may slide, in metres
const IN := 0.006
const OVER := 0.008
const SLIDES := 0.006
# Where a sole ends in front and behind, in metres
const FRONT := 0.02
const BEHIND := -0.02
const STEPS := 30
const STEP := 0.03

class Held extends Animal:
	var held: Dictionary[StringName, float] = {}

	func _apply() -> void:
		# Nothing of what it does by itself
		pose.reset()
		for joint in held: pose.set(joint, held[joint])
		super()

var animal: Held
var state := Animal.State.new()
var soles: PackedInt32Array
var body: CharacterPart

func run() -> void:
	animal = Held.new(Looks.random_look(PawRandom.new(7).next).merged({ species = "cat", hat = "none", clothes = "none", neck = "none", back = "none" }, true))
	root.add_child(animal)
	state.grounded = true
	state.rain = &"none"
	body = load(CharacterShapes.FOLDER + "cat-body-0.res")
	for i in body.positions.size(): if body.joints[i * JOINTS] == LEFT_FOOT: soles.append(i)
	stands()
	tips()
	lifts()
	mirrors()
	animal.free()

# Where all corners of the left foot are
func foot(held: Dictionary) -> PackedVector3Array:
	animal.held.assign(held)
	for i in STEPS: animal.update(state, STEP)
	var all := PackedVector3Array()
	var bones: Array[Transform3D] = []
	for bind in animal.figure.skin.get_bind_count(): bones.append(animal.figure.skeleton.get_bone_global_pose(animal.figure.skin.get_bind_bone(bind)) * animal.figure.skin.get_bind_pose(bind))
	for i in soles:
		var at := Vector3.ZERO
		for k in range(i * JOINTS, (i + 1) * JOINTS): at += bones[body.joints[k]] * body.positions[i] * body.weights[k]
		all.append(at)
	return all

static func low(spots: PackedVector3Array) -> float:
	var least := INF
	for at in spots: least = minf(least, at.y)
	return least

static func middle(spots: PackedVector3Array) -> Vector3:
	var all := Vector3.ZERO
	for at in spots: all += at
	return all / spots.size()

# Whatever the body does over it
func stands() -> void:
	var was := foot({})
	for held: Dictionary in [{ &"rise": -0.04 }, { &"rise": 0.02 }, { &"shift": 0.05 }, { &"sway": 0.2 }, { &"lean": 0.25, &"rise": -0.03 }, { &"twist": 0.3 }]:
		var now := foot(held)
		is_true(absf(low(now) - low(was)) < IN, "%s has a foot %.3f off the ground" % [held, low(now) - low(was)])
		is_true(middle(now).distance_to(middle(was)) < SLIDES, "%s has a foot slide by %.3f" % [held, middle(now).distance_to(middle(was))])

# On whatever part of its sole
func tips() -> void:
	var was := low(foot({}))
	for held: Dictionary in [
		{ &"left_toes": 0.5 }, { &"left_toes": 0.25 }, { &"left_toes": -0.3 }, { &"left_toes": -0.6 }, { &"left_toes": -0.5, &"rise": 0.02 }, { &"left_leg_out": 0.2 }, { &"left_leg_out": 0.35 },
		{ &"left_leg_turn": 0.6 }, { &"left_leg_turn": -0.5 }, { &"left_knee": 0.6 }, { &"left_knee": 1.0 },
	]:
		var now := low(foot(held)) - was
		is_true(now > -IN and now < OVER, "%s has a foot %.3f off the ground" % [held, now])
	var front := func(spots: PackedVector3Array, ahead: bool) -> float:
		var some := PackedVector3Array()
		for i in soles.size(): if (body.positions[soles[i]].z > FRONT) if ahead else (body.positions[soles[i]].z < BEHIND): some.append(spots[i])
		return low(some) - was
	var up := foot({ &"left_toes": 0.5 })
	is_true(front.call(up, true) > 0.03 and front.call(up, false) < OVER, "toes that are up are at %.3f, with the heel at %.3f" % [front.call(up, true), front.call(up, false)])
	var down := foot({ &"left_toes": -0.5 })
	is_true(front.call(down, false) > 0.03 and front.call(down, true) < OVER, "a heel that's up is at %.3f, with the toes at %.3f" % [front.call(down, false), front.call(down, true)])

# As far as it says, and straight up even from someone who leans
func lifts() -> void:
	for lean: float in [0.0, 0.25]: for swing: float in [0.0, -0.5]:
		var was := middle(foot({ &"lean": lean, &"left_leg": swing }))
		var by := middle(foot({ &"lean": lean, &"left_leg": swing, &"left_lift": 0.05 })) - was
		is_true(by.distance_to(Vector3(0, 0.05, 0)) < SLIDES, "a foot lifted by 0.05 with a lean of %.2f and a swing of %.1f moved by %s" % [lean, swing, by])

func mirrors() -> void:
	var one := Joints.new()
	for joint: StringName in [&"left_leg_out", &"left_leg_turn", &"left_knee", &"left_toes", &"left_lift"]: one.set(joint, 0.1)
	one.rise = -0.02
	one.mirror()
	for joint: StringName in [&"right_leg_out", &"right_leg_turn", &"right_knee", &"right_toes", &"right_lift"]: is_equal(one.get(joint), 0.1, "%s in a mirror" % joint)
	for joint: StringName in [&"left_leg_out", &"left_leg_turn", &"left_knee", &"left_toes", &"left_lift"]: is_equal(one.get(joint), 0.0, "%s in a mirror" % joint)
	is_equal(one.rise, -0.02, "how high up a body is in a mirror")
