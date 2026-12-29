class_name ViewAside
extends RefCounted
# Straight from behind, the player's own head hides what they roast and the bobber of what they fish with. When either begins, the
# camera glides over to the side, once, where nothing is in its way. Whoever turns it themselves has it from then on.
#
#   aside.update(player, things)      # every frame, before `OrbitCamera.follow`
#   ViewAside.found(orbit, eyes, spot, most, others)     # which way to look from for `spot` to be next to a head, or null

# How far off to the side it goes, in radians: as far as leaves the spot in the picture, and not at all if not even the least does
const MOST := 0.95
const LEAST := 0.2
# The same for whoever sits across a table, who is hidden just as much, and is better seen from between both
const ACROSS := 1.2
const STEP := 0.05
# How far from the middle of the picture the spot may be, as a share of half its width
const IN_PICTURE := 0.7
# For so far around it, whoever turned the camera while they did it is left alone the next time, in metres
const KEEPS := 4.0
# About how high above the feet they hold a stick over the flames, clear of the stones around them, in metres
const OVER_FIRE := 0.5
# How finely it looks for something in the way, in metres, and how far above the ground it stays for that
const LOOKS_EVERY := 0.25
const ABOVE_GROUND := 0.2
# What has a roof, and how high up all of it ends, in metres
const ROOFED: Array[StringName] = [&"tent", &"shelter"]
const ROOFS := 3.4
# Parts of the way there at which the camera has to have room as well
const ON_THE_WAY: Array[float] = [0.35, 0.7, 1.0]

# What the player does that the camera went aside for, or nothing: &"roast" or &"fish"
var _doing := &""
# Where they were when they last turned the camera themselves meanwhile
var _kept_at := Vector3.INF

# `things` says what else stands around, see World._things
func update(player: Player, things: Callable) -> void:
	var orbit := player.orbit
	var now := _doing_now(player)
	if not now and not _doing: return
	var eyes := player.eyes()
	if now != _doing:
		if not now: orbit.stop_gliding()
		elif not orbit.is_steady and eyes.distance_to(_kept_at) > KEEPS:
			var spot: Variant = _spot(player, now)
			var to: Variant = found(orbit, eyes, spot, MOST, things.call()) if spot != null else null
			if to != null: orbit.glide_to(to)
		_doing = now
		orbit.forget_turns()
	elif now and orbit.was_turned: _kept_at = eyes

# While the camera is on its way up from a board, already to where it sees whoever sits across. That way nothing turns.
func see_across(player: Player, friend: Vector3, others: Array[Prop]) -> void:
	var eyes := player.eyes()
	var to: Variant = found(player.orbit, eyes, Vector3(friend.x, eyes.y, friend.z), ACROSS, others)
	if to != null: player.orbit.yaw = to

static func _doing_now(player: Player) -> StringName:
	if not player.is_playing: return &""
	if player.me.angler.is_fishing: return &"fish"
	return &"roast" if player.me.skewer.phase == &"roast" else &""

static func _spot(player: Player, doing: StringName) -> Variant:
	if doing == &"fish": return player.me.angler.spot
	var fire := Here.land.fire_near(player.body.x, player.body.z)
	return over_fire(fire, player.body.y) if fire else null

static func over_fire(fire: Point, floor_height: float) -> Vector3: return Vector3(fire.x, floor_height + OVER_FIRE, fire.z)

static func found(orbit: OrbitCamera, eyes: Vector3, spot: Vector3, most: float, others: Array[Prop]) -> Variant:
	var to := Vector2(spot.x - eyes.x, spot.z - eyes.z)
	var behind := atan2(to.x, to.y) + PI
	var off := angle_difference(behind, orbit.yaw)
	# As far aside as the picture is wide enough for
	var angle := most
	while angle >= LEAST and _across(orbit, to.length(), angle) > IN_PICTURE: angle -= STEP
	if angle < LEAST or absf(off) >= angle: return null
	# The side it's on already is the shorter way
	var side := -1.0 if off < 0 else 1.0
	for one: float in [side, -side]:
		var goes := angle_difference(orbit.yaw, behind + one * angle)
		if not ON_THE_WAY.all(func(part: float) -> bool: return _has_room(orbit, eyes, orbit.yaw + goes * part, others)): continue
		if _sees(orbit.place_at(eyes, orbit.yaw + goes), spot, others): return orbit.yaw + goes
	return null

# How far from the middle of the picture something that far ahead of the player is then, where 1 is at its edge
static func _across(orbit: OrbitCamera, away: float, angle: float) -> float:
	var size := orbit.get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(orbit.camera.fov / 2.0)) * size.x / size.y
	return away * sin(angle) / (orbit.distance + away * cos(angle)) / half

# Whether nothing is between the camera and the spot, up to what the spot itself is in or on
static func _sees(from: Vector3, spot: Vector3, others: Array[Prop]) -> bool:
	var steps := ceili(from.distance_to(spot) / LOOKS_EVERY)
	var before := from
	for i in range(1, steps - 2):
		var at := from.lerp(spot, i / float(steps))
		if SnowballLanding.is_in_the_way(Here.land, before, at, others): return false
		before = at
	return true

# Whether the camera would be in all that makes up a tree, or a tent or a shelter, or right above it
static func _is_in(prop: Prop, at: Vector3) -> bool:
	var flying: Dictionary = PropKinds.KINDS[prop.kind].flying
	var is_tree: bool = flying and flying.as_a == &"tree"
	if not is_tree and not prop.kind in ROOFED: return false
	if prop.form < 0: Surfaces._look_at(prop)
	var wide: float = flying.reach * prop.scale if is_tree else prop.reach
	return Vector2(at.x - prop.x, at.z - prop.z).length() < wide and at.y < prop.y + (flying.high if is_tree else ROOFS) * prop.scale

# Whether nothing would be between the player and the camera, or around it
static func _has_room(orbit: OrbitCamera, eyes: Vector3, yaw: float, others: Array[Prop]) -> bool:
	var to := orbit.place_at(eyes, yaw)
	var steps := ceili(eyes.distance_to(to) / LOOKS_EVERY)
	var before := eyes
	for prop: Prop in Here.land.near(to.x, to.z) + others: if _is_in(prop, to) and not _is_in(prop, eyes): return false
	# What they sit at is close to them on every side
	for i in range(2, steps + 2):
		var at := eyes.lerp(to, i / float(steps))
		if at.y < Here.land.terrain_height(at.x, at.z) + ABOVE_GROUND: return false
		if SnowballLanding.is_in_the_way(Here.land, before, at, others): return false
		before = at
	return true
