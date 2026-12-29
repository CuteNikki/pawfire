class_name SnowCap
extends RefCounted
## The snow on someone's head after a snowball hit it, and how they take it.

## In seconds: the hit, a moment to think about it, and off with it.
const FLINCH := 0.4
const SHAKE := 1.5
const CALM := 2.3
const OVER := 2.6
const FLIES := SHAKE + 0.2
## The most that piles up.
const LAYERS := 3

static var _mesh: ArrayMesh

var root: MeshInstance3D
## Whether there's anything to do about it at all, for whoever asks that of everyone in every frame.
var is_there := false
var _time := INF
var _layers := 0
## Where the last one came from, in radians to their left.
var _from := 0.0
var _chance := 0.0


## `chance` is a number from 0 to 1, the same one on every screen.
func hit(from: float, chance: float) -> void:
	_layers = mini(LAYERS, _layers + 1) if is_on() else 1
	_from = from
	_chance = chance
	_time = 0.0
	is_there = true


func is_on() -> bool: return _time < OVER
func shaking() -> float: return smoothstep(SHAKE, SHAKE + 0.15, _time) * (1.0 - smoothstep(CALM - 0.3, CALM, _time))


## Returns whether the snow flies off in this moment.
func update(seconds: float) -> bool:
	var before := _time
	_time += seconds
	if not is_on(): is_there = false
	return before < FLIES and _time >= FLIES


func make() -> MeshInstance3D:
	if not _mesh: _mesh = Lumps.ball(Vector3(0.15, 0.075, 0.14), Vector2i(28, 16), 0.05)
	root = MeshInstance3D.new()
	root.mesh = _mesh
	root.material_override = Lumps.snow()
	return root


## `top` is where the head ends, seen from its middle.
func place(head: Transform3D, top: Vector3) -> void:
	var falls := smoothstep(SHAKE + 0.1, SHAKE + 0.45, _time)
	root.visible = is_on() and falls < 1.0
	if not root.visible: return
	var lands := 1.0 + Poses.during(0.0, 0.25, _time) * 0.35
	var size := (0.75 + 0.25 * _layers) * (1.0 - falls)
	var high := maxf(0.01, size * (0.7 + 0.3 * _layers) / lands)
	root.transform = head * Transform3D(Basis.from_scale(Vector3(maxf(0.01, size * lands), high, maxf(0.01, size * lands))), top * 0.97)


func face() -> Array[StringName]:
	if not is_on(): return []
	if _time < FLINCH: return [&"squeezed", &"ouch"]
	if _time > CALM - 0.15: return [&"happy", &"grin"]
	if _time > SHAKE: return [&"squeezed", &"smile"]
	if _chance < 0.4: return [&"happy", &"laugh"]
	if _chance < 0.75: return [&"up", &"oh"]
	return [&"up", &"pout"]


## Changes the pose. Whoever doesn't stand only moves their head.
func flinch(pose: Joints, standing: bool) -> void:
	if not is_on(): return
	var push := Poses.during(-0.12, FLINCH, _time)
	pose.nod -= cos(_from) * push * 0.22
	pose.tilt -= sin(_from) * push * 0.25
	if standing:
		pose.chest_lean -= cos(_from) * push * 0.2
		pose.squash -= push * 0.06
		pose.left_arm += push * 0.6
		pose.right_arm += push * 0.6
	# Up at what's on there
	var looks := smoothstep(FLINCH, FLINCH + 0.15, _time) * (1.0 - smoothstep(SHAKE - 0.15, SHAKE, _time))
	var shakes := shaking()
	pose.look_nod += (-0.16 - pose.look_nod) * looks
	pose.look_turn *= 1.0 - maxf(looks, shakes)
	pose.tilt += sin(_time * 34.0) * 0.26 * shakes
	pose.look_turn += sin(_time * 34.0 - 0.8) * 0.3 * shakes
	if shakes > 0.1: pose.tail_shake = 0.16 * shakes
