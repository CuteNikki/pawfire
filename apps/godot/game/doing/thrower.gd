class_name Thrower
extends Node3D
# Someone making, holding and throwing a snowball: Thrower in snow.ts of Pawfire. The one that flies is up to `Snowballs`.
#
#   var thrower := Thrower.new(animal)     # for the player and for everyone else
#   world.add_child(thrower)
#   thrower.scoop()                        # makes one, `have()` has one already, `throw(yaw)` throws it that way, `stop()` drops it
#   # Every frame, after `animal.update`:
#   thrower.update(seconds, has_no_paws)
#
# For sounds: `phase` and `time`.

# When it's out of the snow, and pressed into shape, as a share of the time that takes
const SCOOPED := 0.45
# How long the arm goes on after it let go, in seconds
const FOLLOWS := 0.3
# Where the right paw is, seen from the chest. The left one is on the other side, if it helps.
const PAW_GROUND := Vector3(-0.07, -0.2, 0.3)
const PAW_PRESS := Vector3(-0.085, 0.02, 0.27)
const PAW_HOLD := Vector3(-0.27, 0.1, 0.15)
const PAW_BACK := Vector3(-0.3, 0.3, -0.16)
const PAW_AHEAD := Vector3(-0.1, 0.24, 0.4)
const PAW_AFTER := Vector3(0.04, -0.04, 0.32)
# How far above the paw the ball lies, in metres
const IN_PAW := 0.06
const CORNERS := Vector2i(18, 12)
const BUMPS := 0.025

static var _mesh: ArrayMesh

# What they do: &"scoop", &"hold", &"throw" or nothing
var phase := &""
# Seconds since that began
var time := 0.0
# Whether there's one to throw
var is_ready: bool:
	get: return phase == &"hold"

var _animal: Animal
var _doing := Snowing.new()
var _ball := ball()
var _paw := PAW_HOLD
# Which way it goes, in the world
var _yaw := 0.0


# A snowball to look at
static func ball() -> MeshInstance3D:
	if not _mesh: _mesh = Lumps.ball(Vector3.ONE * SnowballRules.RADIUS, CORNERS, BUMPS)
	var made := HeldShapes.node(_mesh, Lumps.snow())
	made.visible = false
	return made


func _init(animal: Animal) -> void:
	_animal = animal
	add_child(_ball)


func scoop() -> void: _start(&"scoop")
func have() -> void: _start(&"hold")
func stop() -> void: phase = &""


# Throws it that way, in radians around y
func throw(yaw: float) -> void:
	_yaw = yaw
	_start(&"throw")


func _start(next: StringName) -> void:
	phase = next
	time = 0.0


# After the animal has moved. It isn't there while there's no paw left for it.
func update(seconds: float, has_no_paws := false) -> void:
	time += seconds
	var leaves := SnowballRules.WIND_UP
	if phase == &"scoop" and time > SnowballRules.SCOOP: _start(&"hold")
	if phase == &"throw" and time > leaves + FOLLOWS: stop()
	if not phase or has_no_paws:
		_ball.visible = false
		_animal.snowing = null
		return
	var part := time / SnowballRules.SCOOP
	var helps := phase == &"scoop" and not _animal.has_lamp
	if phase == &"scoop":
		_paw = PAW_GROUND.lerp(PAW_PRESS, Poses.smooth(SCOOPED * 0.7, SCOOPED * 1.3, part))
		# Pressed together twice
		_paw.x -= absf(sin((part - SCOOPED) * 11.0)) * 0.035 * Poses.smooth(SCOOPED, SCOOPED + 0.1, part)
	elif phase == &"hold": _paw = _paw.lerp(PAW_HOLD, 1.0 - exp(-14.0 * seconds))
	else:
		_paw = PAW_HOLD.lerp(PAW_BACK, Poses.smooth(0.0, leaves * 0.7, time))
		_paw = _paw.lerp(PAW_AHEAD, Poses.smooth(leaves * 0.75, leaves * 1.15, time))
		_paw = _paw.lerp(PAW_AFTER, Poses.smooth(leaves * 1.2, leaves + FOLLOWS, time))
	# Above a swim ring, if there's one around whoever throws it
	var paw := _paw + Vector3.UP * _animal.over_ring(_paw)
	var grown := Poses.smooth(SCOOPED * 0.4, 1.0, part) if phase == &"scoop" else 1.0
	_ball.visible = grown > 0.0 and (phase != &"throw" or time < leaves) and _animal.is_visible_in_tree()
	if _ball.visible:
		var at := Vector3(0.0, paw.y, paw.z) if helps else paw + Vector3.UP * IN_PAW
		_ball.global_transform = _animal.chest_place() * Transform3D(Basis.from_scale(Vector3.ONE * grown), at)
	_doing.phase = phase
	_doing.time = time
	_doing.way = _animal.way_to(_animal.position + Vector3(sin(_yaw), 0.0, cos(_yaw))) if phase == &"throw" else 0.0
	_doing.has_right = true
	_doing.right = paw
	_doing.has_left = helps
	_doing.left = Vector3(-paw.x, paw.y, paw.z)
	_animal.snowing = _doing
