class_name Cloth
extends RefCounted
## The hem of a skirt, a coat or a cape, or the ends of a scarf: a little weight on a spring that trails behind whoever wears it. What it
## does to each corner is in `loose_ends.gdshaderinc`.

## Neckwear with ends that hang down.
const ENDS: Array[String] = ["bandana", "scarf"]
## How firmly it follows, and below 1 it swings past where it should be, and back.
const FIRMNESS := 95.0
const DAMPING := 0.42
## How far it trails behind for each m/s, how far it swings from side to side with the steps and when the body sways, in metres.
const TRAILS := 0.019
const MOST_SPEED := 7.0
const STEPS := 0.028
const SWAYS := 0.16
## And for each radian that a leg goes out to its side, how far to that one and how much wider all around, in metres. It pushes the hem
## there at once and however stiff that is, up to this many times as far as something that easily moves.
const LEGS_ASIDE := 0.125
const LEGS_WIDER := 0.06
const LEGS_PUSH := 4.0
## How far it's turned against the body, and how much wider it gets, for each radian a second.
const TURNS := 0.05
const TURNS_WIDER := 0.011
const MOST_TURNING := 9.0
## How much wider it gets for each m/s of falling, how much closer it is on the way up, and the most of both.
const FALLS_WIDER := 0.035
const RISES_CLOSER := 0.012
const MOST_RISING := 5.0
## Under water it floats up.
const FLOATS_WIDER := 0.1
## With legs this far ahead someone begins to sit, and does.
const LEGS_AHEAD := Vector2(0.45, 1.15)
## A leg that kicks gets this far ahead below a hem, and one that's no further than the first isn't held back at all. Beyond that it
## would come through the cloth.
const LEG_KICKS := Vector2(0.45, 0.72)
## And less than that by this much of how far out it is, as a hem is closer there.
const LESS_ASIDE := 0.6
## How much wider it is all around for those who crouch, in metres.
const LOW_WIDER := 0.055
## Longer steps would make the spring overshoot more and more, and after a longer time than this it's where it should be.
const LONGEST_STEP := 1.0 / 60.0
const FORGETS := 0.25
## Less than this can't be seen.
const ALMOST := 0.0004

## How far it swings aside and ahead, how far it's turned, and how much wider it is.
var hem := Vector4.ZERO
## How much it lies on the legs of someone who sits, from 0 to 1, how far ahead the left and the right leg are, from -1 to 1, and how
## easily this kind of cloth moves.
var legs := Vector4.ZERO
## Where it begins to hang: the x and z of the way up there, how high that is now, and how high it is on someone who stands. All 0 for
## what lies in no lap.
var waist := Vector4.ZERO
## How low its owner is on their feet, from 0 to 1, whose knees need more room then.
var low := 0.0
## Whether any of that is different from what's shown.
var is_new := false

var _moves := 0.0
var _around := Vector4.ZERO
var _swings := Vector4.ZERO
var _from := 0.0
var _speed := Vector4.ZERO
var _hem_shown := Vector4.ZERO
var _legs_shown := Vector4.ZERO
var _waist_shown := Vector4.ZERO


## `known` is what the bakery found out about a kind of clothes: how easily it moves, how far around it is, and from how high up it hangs.
func _init(known: Dictionary) -> void:
	if not known: return
	_moves = known.moves
	_around = Vector4(known.around[0], known.around[1], known.around[2], known.around[3])
	if _around: _from = known.from


## How fast the hem goes, in m/s.
func swings() -> float: return _speed.length()


## `turning` is in radians a second, `rising` in m/s, `stride` where it is in its steps, in radians, and `hips` where those are.
func update(pose: Joints, speed: float, turning: float, rising: float, stride: float, is_sinking: bool, seconds: float, hips := Transform3D(Basis.IDENTITY, Animal.HIPS_AT)) -> void:
	# Whoever sits or lies there has it lying around them
	var free := 1.0 - pose.rest
	var walks := minf(1.0, speed)
	var turned := clampf(turning, -MOST_TURNING, MOST_TURNING)
	var rises := clampf(rising, -MOST_RISING, MOST_RISING)
	var to := Vector4(
		sin(stride) * walks * STEPS - (pose.sway + pose.chest_sway) * SWAYS,
		-minf(speed, MOST_SPEED) * TRAILS + cos(stride * 2.0) * walks * STEPS * 0.4,
		-turned * TURNS,
		absf(turned) * TURNS_WIDER + (-rises * FALLS_WIDER if rises < 0.0 else -rises * RISES_CLOSER) + float(is_sinking) * FLOATS_WIDER
	) * free
	if seconds > FORGETS:
		_swings = to
		_speed = Vector4.ZERO
	else:
		var steps := maxi(1, ceili(seconds / LONGEST_STEP))
		var step := seconds / steps
		var slowing := 2.0 * DAMPING * sqrt(FIRMNESS)
		for i in steps:
			_speed += ((to - _swings) * FIRMNESS - _speed * slowing) * step
			_swings += _speed * step
	hem = _swings
	# The ends of a scarf are too far up for that
	var push := free * minf(1.0 / _moves, LEGS_PUSH) if _from else 0.0
	hem.x += (pose.left_leg_out - pose.right_leg_out) * LEGS_ASIDE * push
	hem.w += ((absf(pose.left_leg_out) + absf(pose.right_leg_out)) * LEGS_WIDER + low * LOW_WIDER) * push
	var lap := smoothstep(LEGS_AHEAD.x, LEGS_AHEAD.y, -(pose.left_leg + pose.right_leg) / 2.0) * pose.rest
	legs = Vector4(lap, _ahead(pose.left_leg), _ahead(pose.right_leg), _moves)
	if _from and lap > 0.0:
		var up := hips.basis.y.normalized()
		waist = Vector4(up.x, up.z, up.dot(hips * (Vector3.UP * _from - Animal.HIPS_AT)), _from)
	is_new = (legs - _legs_shown).length_squared() > ALMOST * ALMOST or (waist - _waist_shown).length_squared() > ALMOST * ALMOST or (hem - _hem_shown).length_squared() > ALMOST * ALMOST


## How far ahead a leg is, and above 1 by how much it's raised higher than that.
static func _ahead(leg: float) -> float: return -sin(leg) if leg > -PI / 2.0 else 1.0 - PI / 2.0 - leg


## How far a leg that `swing`s ahead gets, in radians below 0, with this around it: whoever sits has it on their lap.
func holds_back(swing: float, out: float, rest: float) -> float:
	if not _from: return swing
	var free := maxf(0.0, LEG_KICKS.x - maxf(0.0, out) * LESS_ASIDE)
	if swing >= -free: return swing
	var most := LEG_KICKS.y - LEG_KICKS.x
	return lerpf(-free - most * tanh((-swing - free) / most), swing, rest)


## Nothing swings any more.
func come_to_rest() -> void:
	hem = Vector4.ZERO
	_swings = Vector4.ZERO
	_speed = Vector4.ZERO


## Has meshes know what kind of cloth it is.
func put_on(meshes: Array[MeshInstance3D]) -> void:
	for one in meshes: one.set_instance_shader_parameter(&"cloth_around", _around)
	show_on(meshes)


## Has meshes forget how the last one hung, or whatever hangs there next would begin like that.
static func take_off(meshes: Array[MeshInstance3D]) -> void:
	for one in meshes: for what: StringName in [&"hem", &"legs", &"cloth_around", &"waist"]: one.set_instance_shader_parameter(what, Vector4.ZERO)


## Hands it to what's drawn.
func show_on(meshes: Array[MeshInstance3D]) -> void:
	for one in meshes:
		one.set_instance_shader_parameter(&"hem", hem)
		one.set_instance_shader_parameter(&"legs", legs)
		one.set_instance_shader_parameter(&"waist", waist)
	_hem_shown = hem
	_legs_shown = legs
	_waist_shown = waist
