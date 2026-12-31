class_name OrbitCamera
extends Node3D
# A camera on a string around the player: move the mouse or drag to turn, scroll or pinch to zoom (controls.ts)
#
#   orbit.input(event)                        # for whatever nobody else wanted
#   orbit.follow(target, seconds, in_air)     # every frame

# How far up and down it looks, in radians. Below `PITCH_LOW` it stays where it is and only looks up.
const PITCH_MIN := -1.2
const PITCH_LOW := -0.1
const PITCH_MAX := 1.25
# How close it gets to the player, and how far away, in metres
const CLOSEST := 2.0
const FURTHEST := 12.0
# How far a drag goes, in radians for every pixel, and a mouse that is held in place, which does nothing else
const DRAG := Vector2(0.005, 0.004)
const LOOK := Vector2(0.003, 0.0025)
# The character turns this much further than the camera would, as there's nothing else to look at
const SPIN := 2.4
# How much closer one step of the wheel gets
const WHEEL := 1.155
# It goes up and down with the player so quickly, or least of all in the air for those who want less motion, and more the further
# off they get, from and to so many metres, as that's no jump anymore
const RISES := 10.0
const RISES_LEAST := 0.6
const RISES_FROM := 1.5
const RISES_TO := 3.0
const GLIDES := 12.0
const ZOOMS := 6.0
const FOLLOWS := 18.0
# How long it takes to go around to where something else than the player wants it, in seconds, and how far they turn it for that to be
# over, in radians. A hand that rests on the mouse moves it a bit here and there, which isn't turning it: what counts is how far it
# gets from where it was, and all of that is forgotten in about so many seconds.
const GOES_AROUND := 1.6
const TURNS_AT_LEAST := 0.03
const TURNS_FADE := 1.0
# How high it stays above whatever is below it, in metres, and above the sea
const ABOVE_FLOOR := 0.45
const ABOVE_SEA := 0.1
# And how high above the ground it looks at the player, for a rise in it not to hide them. It looks for one at some of so many steps on
# the way there: right in front of them there's none, and the camera would have to be far up to see past it.
const PAST_RISES := 0.4
const RISES_STEPS := 8
const RISES_FIRST := 3
const NEAR := 0.1
# What's closer to it than this isn't drawn, in metres. Depth gets coarser with the distance, and the further away `near` is, the
# finer it stays: from high up in the air, docks and logs flickered with what lies right below them. So it's one of these: the last
# one that's no more than such a share of how high up the camera is and of how far away from the player. Shadows go along with it,
# and would shimmer if it changed all the time.
const NEARS: Array[float] = [NEAR, 0.25, 0.5, 1.0]
const NEAR_OF_HEIGHT := 0.4
const NEAR_OF_DISTANCE := 0.2
# It only gets smaller again once it's this much too large, or it would go back and forth
const NEAR_KEEPS := 1.15
const FAR := Sea.ENDS

# The sideways part of a drag goes here instead, in radians, to turn something else than the camera
signal spun(angle: float)
# The player came closer or went further away
signal zoomed

var camera := Camera3D.new()
var yaw := 0.0
var pitch := 0.3
var distance := 5.2
var closest := CLOSEST
var furthest := FURTHEST
# How much further than usual it turns and zooms
var sensitivity := 1.0
var zoom_speed := 1.0
var is_reversed := false
# Whether it stays right with the player, who may be faster than anyone on foot
var keeps_up := false
# Whether it turns without a glide, and stays down when the player jumps
var is_steady := false
# Whether it can turn away from the player, up to the sky
var looks_up := true
# Whether something else has the mouse and the fingers
var is_off := false
# Whether something else takes it closer to things than it would get by itself, such as over a board
var gets_closer := false
# Where tests hold it, as [its place, what it looks at] in the world, or nothing
var held: Array[Vector3] = []
var spins := false
# Whether the player turned it themselves since `forget_turns`
var was_turned := false
# And came closer or went further away
var was_zoomed := false

var _fingers: Dictionary[int, Vector2] = {}
var _is_dragging := false
var _focus := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.3
var _distance := 5.2
var _near := NEAR
var _shifted := Vector2.ZERO
# How far `glide_to` turns it in all, aside and up, in radians, and how much further away it goes, in metres. And how much of that is
# done, from 0 to 1.
var _goes := Vector3.ZERO
var _gone := 0.0
var _turned := Vector2.ZERO
var _heights := PackedFloat32Array()

func _init() -> void:
	camera.near = NEAR
	camera.far = FAR
	camera.fov = 50.0
	camera.environment = ScreenColors.environment()
	add_child(camera)

func input(event: InputEvent) -> void:
	# What the engine makes of fingers for menus
	if event.device == InputEvent.DEVICE_ID_EMULATION: return
	# The stick has it again
	_fingers.erase(TouchStick.taken)
	if event is InputEventMouseButton: _press(event)
	elif event is InputEventMouseMotion: _move(event)
	elif event is InputEventScreenTouch:
		if event.pressed and not is_off: _fingers[event.index] = event.position
		else: _fingers.erase(event.index)
	elif event is InputEventScreenDrag: _drag(event)
	elif event is InputEventMagnifyGesture and not is_off: zoom(1.0 / event.factor)

func _press(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE: _is_dragging = event.pressed and not HeldMouse.is_held() and not is_off
		MOUSE_BUTTON_WHEEL_UP: if event.pressed and not is_off: zoom(pow(WHEEL, -_steps(event)))
		MOUSE_BUTTON_WHEEL_DOWN: if event.pressed and not is_off: zoom(pow(WHEEL, _steps(event)))

# Touchpads scroll by parts of a step
static func _steps(event: InputEventMouseButton) -> float: return clampf(event.factor, 0.05, 1.0) if event.factor > 0 else 1.0

func _move(event: InputEventMouseMotion) -> void:
	if HeldMouse.is_held():
		if HeldMouse.points: return
		turn(event.relative.x * LOOK.x * sensitivity)
		tilt(event.relative.y * LOOK.y * sensitivity)
		return
	# Let go where nobody noticed
	if not event.button_mask: _is_dragging = false
	if _is_dragging and not is_off: _pull(event.relative)

func _drag(event: InputEventScreenDrag) -> void:
	if is_off: return
	# The stick had it until now
	if event.index == TouchStick.given and not event.index in _fingers: _fingers[event.index] = event.position
	if not event.index in _fingers: return
	var apart := _apart()
	# Two fingers each count for half, and zoom by how much further apart they get
	var by := (event.position - _fingers[event.index]) / _fingers.size()
	_fingers[event.index] = event.position
	if apart: zoom(apart / maxf(1.0, _apart()))
	_pull(by)

func _pull(by: Vector2) -> void:
	turn(by.x * DRAG.x * (SPIN if spins else sensitivity))
	tilt(by.y * DRAG.y * (1.0 if spins else sensitivity))

func _apart() -> float:
	if _fingers.size() != 2: return 0.0
	var both := _fingers.values()
	return (both[0] as Vector2).distance_to(both[1])

# Around the player, or the player themselves if they are what spins, in radians
func turn(angle: float) -> void:
	if spins:
		spun.emit(angle)
		return
	yaw -= angle
	_take_over(Vector2(angle, 0))

func tilt(angle: float) -> void:
	_take_over(Vector2(0, angle))
	# Not next to a menu, where it's the character that is dragged around
	var way := -1.0 if is_reversed and not spins else 1.0
	pitch = clampf(pitch + angle * way, PITCH_MIN if looks_up else PITCH_LOW, PITCH_MAX)

# Goes around the player to there, slowly, unless they turn it themselves. How far away it is goes on in that case, but not once they
# zoom.
func glide_to(way: float, up := pitch, away := distance) -> void:
	_goes = Vector3(angle_difference(yaw, way), up - pitch, away - distance)
	_gone = 0.0

func stop_gliding() -> void: _goes = Vector3.ZERO

# At once to where it glides to
func finish_gliding() -> void: _go_around(GOES_AROUND)

func forget_turns() -> void:
	was_turned = false
	was_zoomed = false
	_turned = Vector2.ZERO

func _take_over(by: Vector2) -> void:
	_turned += by
	if _turned.length() < TURNS_AT_LEAST: return
	was_turned = true
	_goes = Vector3(0, 0, _goes.z)

func _go_around(seconds: float) -> void:
	if not _goes: return
	var next := minf(1.0, _gone + seconds / GOES_AROUND)
	var part := _goes * (smoothstep(0.0, 1.0, next) - smoothstep(0.0, 1.0, _gone))
	yaw += part.x
	pitch += part.y
	distance += part.z
	_gone = next
	if next == 1.0: stop_gliding()

# Where it is once it looks at `target` from that side, if nothing is below it
func place_at(target: Vector3, way: float, up := pitch, away := distance) -> Vector3: return _around(target, way, up, away)

static func _around(target: Vector3, way: float, up: float, away: float) -> Vector3:
	var tilted := maxf(up, PITCH_LOW)
	return target + Vector3(sin(way) * cos(tilted), sin(tilted), cos(way) * cos(tilted)) * away

# Closer below 1, further away above it
func zoom(factor: float) -> void:
	was_zoomed = true
	_goes.z = 0.0
	distance = clampf(distance * pow(factor, 1.0 if spins else zoom_speed), closest, furthest)
	zoomed.emit()

# Goes straight to where it is headed, without the glide
func snap(target: Vector3) -> void:
	_focus = target
	_yaw = yaw
	_pitch = pitch
	_distance = distance

# Goes along to where the player was put, seeing them from the same side as before, on its way to where it is headed
func carry(shift: Vector3, turned: float) -> void:
	_focus += shift
	# The short way around
	_yaw = yaw - angle_difference(_yaw + turned, yaw)

func follow(target: Vector3, seconds: float, in_air := false) -> void:
	if held:
		camera.look_at_from_position(held[0], held[1])
		return
	_go_around(seconds)
	_turned *= exp(-seconds / TURNS_FADE)
	var glide := 1.0 if is_steady else 1.0 - exp(-GLIDES * seconds)
	var height := _focus.y
	# Over to wherever someone washes ashore at an even pace, rather than in a flash
	var far := 0.0 if keeps_up else maxf(0.0, _focus.distance_to(target) - 1.0)
	_focus = _focus.lerp(target, 1.0 - exp(-FOLLOWS / (1.0 + far * 1.5) * seconds))
	# Gently up and down, for whoever lies down or gets up
	var rises := lerpf(RISES_LEAST, RISES, smoothstep(RISES_FROM, RISES_TO, absf(target.y - height))) if is_steady and in_air else RISES
	if not keeps_up: _focus.y = lerpf(height, target.y, 1.0 - exp(-rises * seconds))
	_yaw += (yaw - _yaw) * glide
	_pitch += (pitch - _pitch) * glide
	_distance += (distance - _distance) * (1.0 if is_steady else 1.0 - exp(-ZOOMS * seconds))
	var tilted := maxf(_pitch, PITCH_LOW)
	var at := _around(_focus, _yaw, _pitch, _distance)
	if Here.land:
		var below := maxf(Here.land.floor_height(at.x, at.z, _focus.y), 0.0)
		at.y = _over_rises(maxf(at.y, maxf(below + ABOVE_FLOOR, ABOVE_SEA)), at)
		_see_from(NEAR if gets_closer else minf((at.y - below) * NEAR_OF_HEIGHT, at.distance_to(_focus) * NEAR_OF_DISTANCE))
	camera.look_at_from_position(at, _focus)
	camera.rotate_object_local(Vector3.RIGHT, tilted - _pitch)

# How high up it sees the player from `at` past the ground between them, or `high` if that's enough
func _over_rises(high: float, at: Vector3) -> float:
	_heights.clear()
	Here.land.add_heights(_heights, _focus, at, RISES_STEPS, RISES_FIRST, RISES_STEPS - 1)
	for i in _heights.size(): high = maxf(high, _focus.y + (_heights[i] + PAST_RISES - _focus.y) * RISES_STEPS / (i + RISES_FIRST))
	return high

# Has `near` at no more than `most`, see `NEARS`
func _see_from(most: float) -> void:
	var next := NEAR
	for one in NEARS: if one <= most or (one <= _near and one <= most * NEAR_KEEPS): next = one
	if next == _near: return
	_near = next
	shift(_shifted)

# How far the picture is moved over, as a share of its height, for the character to stand next to a menu
func shift(by: Vector2) -> void:
	_shifted = by
	# Half of the picture is as high as this at the distance of `near`
	var half := _near * tan(deg_to_rad(camera.fov / 2.0))
	camera.set_frustum(half * 2.0, Vector2(by.x, -by.y) * half * 2.0, _near, FAR) if by else camera.set_perspective(camera.fov, _near, FAR)
