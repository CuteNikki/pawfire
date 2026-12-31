class_name Company
extends WorldPart
# Everyone else at the camp: who comes and goes, what they do together, and how much care each of them gets in a frame

# From this many others on it's a crowd, where names far away would only cover each other
const CROWD := 16
# How many ms of a frame there are for making the characters of those who are here already
const ARRIVALS := 4.0
# How big a ball around the middle of someone is, for them and their shadow to be in the picture, and for them alone with whatever they hold,
# in metres, and how high up that middle is
const AROUND := 3.0
const BODY := 1.5
const MIDDLE := Vector3(0.0, 0.5, 0.0)
# Where `Camera3D.get_frustum` has those of its sides
const PLANE_LEFT := 2
const PLANE_TOP := 3
const PLANE_RIGHT := 4
const PLANE_BOTTOM := 5
# Whoever the camera is about to be in would hide the player, and be cut open. So they fade within so many metres of it, or such a share of
# how far away from the player it is, as those next to the player are close to it as well once it is. Next to a board it's only so many: the
# one on the other side of it belongs in the picture. They come back once it's so much further away again. It's measured from around the
# line between their hips and their head, both as high up, and so far around it.
const BY_CAMERA := 1.2
const BY_CAMERA_SHARE := 0.24
const BY_BOARD := 0.3
const FURTHER := 0.25
const HIPS := Vector3(0.0, 0.25, 0.0)
const HEAD := Vector3(0.0, 0.85, 0.0)
const WIDE := 0.3
# How long that takes, in seconds, like for trees
const FADES := OutOfBranches.FADES
# After a pat, the other one bows down for so long, in seconds, and a hug waits so long for the other one to join in
const BOWS := 2.75
const HUG_PATIENCE := 1.0
# What others do is seen this much later than where they are, in ms
const OTHERS_WAIT := 50.0

# Those who are here but not to be seen yet, the closest first
var _waiting: Array[Dictionary] = []
# What others did, for when they're seen to be there: [at, what to do]
var _soon: Array[Array] = []
# The characters of everyone, made anew when someone comes or leaves
var _animals: Array[Animal] = []
# The player, and those others who don't only stand around in this frame
var moved: Array[Avatar] = []

func is_crowded() -> bool: return others.size() >= CROWD

func add(one: Dictionary) -> void:
	if others.has(one.id) or not session.motions.has(one.id): return
	var other := RemoteAvatar.new(one, session.motions[one.id])
	others[one.id] = other
	world.lamps.add(other.lamp.light)
	everyone[one.id] = other
	world.add_child(other)
	above.add(other.tag)
	wet_rod(other.angler)

# What someone's line does to the water
func wet_rod(angler: Angler) -> void:
	angler.splashed.connect(func(at: Vector3, size: float) -> void: scene.nature.splashes.plop(at.x, at.z, size))
	angler.rippled.connect(func(at: Vector3, wide: float) -> void: scene.nature.splashes.ring(at.x, at.z, wide))
	angler.sprayed.connect(func(at: Vector3, count: int, speed: float) -> void: scene.nature.splashes.spray(at, count, speed))

# `at_once` is for when all of them are gone, as the player is somewhere else
func remove(id: String, at_once := false) -> void:
	_waiting = _waiting.filter(func(one: Dictionary) -> bool: return one.id != id)
	var other: RemoteAvatar = others.get(id)
	if not other: return
	if other.tag.slot: above.hide_label(AboveWorld.neighbor_slot)
	above.take_out(other.tag)
	world.lamps.remove(other.lamp.light)
	if at_once: other.queue_free()
	else: other.leave()
	others.erase(id)
	everyone.erase(id)
	_animals = []
	moved.erase(other)
	world.walkers.forget(id)
	world.listening.forget(id)

func clear() -> void:
	_waiting.clear()
	_soon.clear()
	for id: String in others.keys(): remove(id, true)

# Those who were here before the player, for `add_waiting`
func expect(all: Array) -> void:
	var here := player.body.place()
	_waiting.assign(all.filter(func(one: Dictionary) -> bool: return one.id != session.you))
	_waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_squared_to(CampNews.vector(a.pose)) < here.distance_squared_to(CampNews.vector(b.pose)))

# Adds them,  as many as there's time for, and at least one
func add_waiting() -> void:
	var until := ServerClock.here() + ARRIVALS
	while _waiting:
		add(_waiting.pop_front())
		if ServerClock.here() >= until: return

# Others are seen a moment late, so what they do with their paws has to wait for that too
func once_seen(id: String, now: float, run: Callable) -> void:
	if id == session.you: run.call(me)
	else:
		var delay: float = session.motions[id].delay() if session.motions.has(id) else 0.0
		# Not by way of `others`, or this would keep itself
		var them := others
		_soon.append([now + delay + OTHERS_WAIT, func() -> void: if them.has(id): run.call(them[id])])

func do_soon(now: float) -> void:
	if not _soon: return
	var due := _soon.filter(func(one: Array) -> bool: return now >= one[0])
	_soon = _soon.filter(func(one: Array) -> bool: return now < one[0])
	for one: Array in due: one[1].call()

# Brings those who pat or hug together, and ends it once one of them is gone
func join_paws() -> void:
	player.errands.patting = null
	for one: Avatar in everyone.values():
		var animal := one.animal
		if not Animal.is_touch(animal.emote): continue
		if animal.other == session.you and animal.emote == &"pat": player.errands.patting = one
		var other: Avatar = everyone.get(animal.other)
		if not other or other.at().distance_to(one.at()) > Protocol.TOUCH_REACH: animal.stop_looping()
		elif animal.emote == &"pat":
			var is_mutual: bool = animal.patting.can_be_mutual(other.animal) and everyone.get(other.animal.other) == one
			if animal.patting.is_about_to(): animal.patting.reach_for_head(other.animal, is_mutual, _room_to_step(one, other))
			else: animal.patting.reach_for_head(other.animal, is_mutual)
			if animal.emote_seconds < BOWS: other.animal.patted.offer(other.animal.way_to(one.at()), animal.is_patting())
		else:
			animal.hold(other.animal)
			if other.animal.emote != &"hug" and animal.emote_seconds > HUG_PATIENCE: animal.stop_looping()

# How far one of them can step towards the other one, in metres, before a log or a wall is in the way
func _room_to_step(one: Avatar, other: Avatar) -> float:
	var body := Body.new()
	body.x = one.at().x
	body.y = one.at().y
	body.z = one.at().z
	body.grounded = true
	var way := Vector2(other.at().x - body.x, other.at().z - body.z)
	return Movement.free_way(Here.land, body, way.normalized(), Pats.STEPS, Here.extras.in_season(StringName(world.season_seen())), one.animal.has_floatie) if way else 0.0

# Everyone else where they are, with less care for those who are far away or not in the picture
func show(now: float, seconds: float) -> void:
	var camera := orbit.camera
	var from := camera.global_position
	var crowded := is_crowded()
	Figure.pixel = Figure.usual_pixel * 1080.0 / maxf(1.0, above.size.y) * tan(deg_to_rad(camera.fov / 2)) / tan(deg_to_rad(25.0))
	# However many there are, the player's own is always one of the first to look at
	me.animal.set_distance(player.eyes().distance_to(from), false)
	# Whoever is behind the camera is outside of one of its sides as well
	var sides := camera.get_frustum()
	var left := sides[PLANE_LEFT]
	var right := sides[PLANE_RIGHT]
	var top := sides[PLANE_TOP]
	var bottom := sides[PLANE_BOTTOM]
	var here := me.at()
	var names: StringName = Settings.of(&"names")
	var hides_all := names == &"nobody"
	var hides_most := names == &"friends"
	var time := session.clock.time(now)
	var is_dressing := world.view.is_dressing()
	var fades_within := BY_BOARD if orbit.gets_closer else minf(BY_CAMERA, player.eyes().distance_to(from) * BY_CAMERA_SHARE)
	moved = [me]
	for id in others:
		var other := others[id]
		var at := other.at()
		var middle := at + MIDDLE
		var outside := maxf(maxf(left.distance_to(middle), right.distance_to(middle)), maxf(top.distance_to(middle), bottom.distance_to(middle)))
		var is_nameless: bool = hides_all or (hides_most and not session.friend_calls.is_close(id))
		var tag := other.tag
		if tag.is_nameless != is_nameless: tag.is_nameless = is_nameless
		var distance := at.distance_to(from)
		if distance < BY_CAMERA + FURTHER + WIDE + HEAD.y or other.animal.figure.gone > 0.0:
			var closest := Geometry3D.get_closest_point_to_segment(from, at + HIPS, at + HEAD)
			other.make_way(closest.distance_to(from) - WIDE, fades_within, seconds)
		var has_label := other.show_at(time, now, seconds, orbit.yaw, distance, at.distance_to(here), outside <= BODY, outside <= AROUND, crowded)
		if has_label or tag.slot or tag.is_pointed_out: above.place(tag, other.label_spot())
		else: above.hide_label(tag)
		if not other.rests: moved.append(other)
		# While the player's character poses, nobody stands in front of the camera
		var is_shown := not other.is_away and (not is_dressing or not _is_in_the_way(at, from))
		if other.visible != is_shown:
			other.visible = is_shown
			world.walkers.show(id, is_shown)

func _is_in_the_way(at: Vector3, from: Vector3) -> bool:
	var eyes := player.eyes()
	var chest := Vector3(at.x, eyes.y, at.z)
	var way := eyes - from
	var part := clampf((chest - from).dot(way) / way.length_squared(), 0.0, 1.0)
	return part <= 0.95 and chest.distance_to(from + way * part) <= 0.9

func use_paws(seconds: float) -> void:
	var time := session.now()
	if _animals.size() != everyone.size():
		_animals = []
		for one: Avatar in everyone.values(): _animals.append(one.animal)
	for one in moved: one.use_paws(seconds, time, _animals)

# What those do to the water who are in it, or shake it off
func splash(seconds: float) -> void:
	var splashes := scene.nature.splashes
	for one: Avatar in everyone.values():
		if one is RemoteAvatar and one.is_away: continue
		one.skewer.stir(splashes)
		var animal := one.animal
		if animal.sinking() > 0: splashes.struggle(one.at(), animal.sinking(), seconds)
		if animal.swims() and animal.swimming.kicks(): splashes.kick(animal.foot_at(0), seconds)
		if animal.soaked(): splashes.fling(one.at(), animal.soaked(), animal.shaking(), seconds)
