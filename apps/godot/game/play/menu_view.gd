class_name MenuView
extends RefCounted
# How the camera looks at the player's own character next to a menu, before playing and in the wardrobe (game.ts). It stands in the
# middle of what the menu leaves free, as big as fits.

# From where the camera looks: that much beside where the character does
const YAW := 0.12
# The same for what's on its back, a bit from the side, as tails are in front of it
const YAW_BEHIND := 2.6
const PITCH := 0.05
const DISTANCE := 2.6
# The room the character gets, in metres, the height of its middle, and the least part of the screen for it
const WIDE := 1.15
const HIGH := 1.6
const MIDDLE := 0.64
const LEAST := 0.25
# How much closer and further away than that scrolling goes there
const ZOOM_LEAST := 0.58
const ZOOM_MOST := 1.7
const FIELD_OF_VIEW := 50.0
# How the camera looks at first once they play
const PLAY_PITCH := 0.3
# The time of day for looking at characters and their colors
const HOUR := 10.0
const SHIFTS := 12.0
# How wide a board is at most to both sides, as a share of the height it has to fit in, and the room that all buttons at the top
# need on a phone, in pixels
const BOARD_HALF := 0.6
const BUTTONS := 352.0

var world: World
# How much of the screen the menu covers, in pixels
var left := 0.0
var bottom := 0.0
var top := 0.0
# How far away the whole character just fits next to the menu, in metres
var fit := DISTANCE
# Where the camera was before the character had to pose for it while playing: { yaw, pitch, distance }
var _posing := {}
# Whether it's about what they have on their back
var _is_behind := false
# How large the screen was when the page last said how much of it it covers
var _fitted_to := Vector2.ZERO
var _shift := Vector2.ZERO
# What the picture was last fitted to
var _safe := Vector4.ZERO

func _init(its_world: World) -> void: world = its_world

func is_posing() -> bool: return not world.player.is_playing or not _posing.is_empty()
# Whether that's in the middle of playing
func is_dressing() -> bool: return not _posing.is_empty()

func set_covered(its_left: float, its_bottom: float, its_top: float) -> void:
	left = its_left
	bottom = its_bottom
	top = its_top
	resize()
	if not world.player.is_playing: world.orbit.snap(eyes())
	# Further away than before, there may be something in between now
	elif is_dressing() and not world.orbit.was_turned: _look_at_them(_fitted_to == world.above.size)
	_fitted_to = world.above.size

# At the character from the front, as before playing
func look_at_first() -> void:
	var orbit := world.orbit
	orbit.yaw = Here.land.heading + YAW
	orbit.pitch = PITCH
	orbit.distance = fit
	orbit.spins = true
	resize()
	orbit.snap(eyes())

# Whether the camera looks at the character from the front while playing
func set_posing(on: bool) -> void:
	if not world.player.is_playing or on == is_dressing(): return
	var orbit := world.orbit
	world.stick.is_on = not on
	if on:
		orbit.finish_gliding()
		_posing = { yaw = orbit.yaw, pitch = orbit.pitch, distance = orbit.distance }
		_is_behind = false
		_fitted_to = Vector2.ZERO
		orbit.forget_turns()
	else:
		orbit.yaw += angle_difference(orbit.yaw, _posing.yaw)
		orbit.pitch = _posing.pitch
		orbit.distance = _posing.distance
		_posing = {}
	resize()
	if on: _look_at_them()

func forget() -> void: _posing = {}

# How far away the camera is while they play, in metres: wherever the player last had it, also the next time and at another camp
static func play_distance() -> float: return Settings.of(&"distance") / 10.0
func keep_distance() -> void: if not is_posing(): Settings.change({ &"distance": roundi(world.orbit.distance * 10) })

# Around to what the character has on its back, or to its front again, the short way
func look_behind(on: bool) -> void:
	if not is_posing(): return
	_is_behind = on
	_look_at_them()

# The short way around to where nothing is in between, which can only be while they play. Only when there's another picture to be seen,
# so it doesn't go around with everyone who walks by, and if it `stays`, only for a better one.
func _look_at_them(stays := false) -> void:
	var orbit := world.orbit
	var player := world.player
	var facing := player.yaw + (YAW_BEHIND if _is_behind else 0.0)
	var to := Vector2(facing + (0.0 if _is_behind else YAW), orbit.pitch)
	if is_dressing():
		var others := Here.extras.in_season(StringName(world.season_seen())) if Here.extras else Extras.NONE
		var heads := PackedVector3Array(world.others.values().filter(func(one: RemoteAvatar) -> bool: return one.visible).map(func(one: RemoteAvatar) -> Vector3: return one.animal.bone_place(Bones.HEAD) * AboveWorld.HEAD_MIDDLE))
		var hidden := ViewAside.HIDDEN_ON_PHONES if Ui.is_narrow() or Ui.is_flat() else ViewAside.HIDDEN
		to = ViewAside.on_them(orbit, eyes(), player.eyes(), Vector3(player.body.x, player.body.y, player.body.z), facing, Vector2(to.x, PITCH), others, heads, Vector2(orbit.yaw, orbit.pitch) if stays else Vector2.INF, hidden)
	orbit.yaw += angle_difference(orbit.yaw, to.x)
	orbit.pitch = to.y

func eyes() -> Vector3:
	if not is_posing(): return world.player.eyes()
	var player := world.player
	var low := player.eyes().y - player.body.y
	# From all of them up to their face, the closer the player zooms in on it
	var closer := smoothstep(0.0, 1.0 - ZOOM_LEAST, 1.0 - world.orbit.distance / fit)
	return player.eyes(lerpf(minf(low, MIDDLE + world.me.taller() / 2.0), low, closer))

func resize() -> void:
	var size := world.above.size
	if not size.x or not size.y: return
	var orbit := world.orbit
	_safe = Ui.safe
	# That's for what isn't behind the bars of a phone. There's more to see in there, nothing gets larger for it.
	var seen := deg_to_rad(float(Settings.of(&"field_of_view")))
	orbit.camera.fov = FIELD_OF_VIEW if is_posing() else rad_to_deg(atan(tan(seen / 2) * size.y / (size.y - Ui.safe.y - Ui.safe.w)) * 2)
	orbit.looks_up = not is_posing()
	if is_posing():
		# Not even next to a menu that covers nearly everything does it end up far away
		var wide := maxf(size.x * LEAST, size.x - left)
		var high := maxf(size.y * LEAST, size.y - bottom - top)
		var metres := maxf(WIDE / wide, (HIGH + world.me.taller()) / high) * size.y
		var next := metres / (2 * tan(deg_to_rad(orbit.camera.fov / 2)))
		# Still zoomed in as much as before
		var zoom := 1.0 if orbit.furthest == OrbitCamera.FURTHEST else orbit.distance / fit
		fit = next
		orbit.distance = fit * zoom
		orbit.closest = fit * ZOOM_LEAST
		orbit.furthest = fit * ZOOM_MOST
	else:
		orbit.closest = OrbitCamera.CLOSEST
		orbit.furthest = OrbitCamera.FURTHEST
	_shift = _wanted_shift() if not world.player.is_playing else _shift
	orbit.shift(_shift / size.y)

func _wanted_shift() -> Vector2:
	if is_posing(): return Vector2(-left / 2.0, (bottom - top) / 2.0)
	# In the middle of what isn't behind those bars
	var middle := Vector2(0, (Ui.safe.w - Ui.safe.y) / 2)
	if not world.table.wants_panel: return middle
	# On a phone held sideways, the buttons at the top would be over the far corner of the board
	var size := world.above.size
	var half := (size.y - Ui.safe.y - Ui.safe.w - world.table.panel()) * BOARD_HALF
	var over := clampf(size.x / 2.0 + half - (size.x - BUTTONS - Ui.safe.z), 0.0, maxf(0.0, size.x / 2.0 - half)) if Ui.is_flat() and Ui.device == &"touch" else 0.0
	return middle + Vector2(over, world.table.panel() / 2.0)

func update(seconds: float) -> void:
	if _safe != Ui.safe: resize()
	var wanted := _wanted_shift()
	if _shift == wanted: return
	_shift = _shift.lerp(wanted, 1 - exp(-SHIFTS * seconds))
	if _shift.distance_to(wanted) < 0.5: _shift = wanted
	world.orbit.shift(_shift / world.above.size.y)
