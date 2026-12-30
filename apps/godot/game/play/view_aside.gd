class_name ViewAside
extends RefCounted
# Straight from behind, the player's own head hides what they roast and the bobber of what they fish with. When either begins, the
# camera glides over to the side, once, where nothing is in its way. Whoever turns it themselves has it from then on.
#
#   aside.update(player, things, heads)      # every frame, before `OrbitCamera.follow`
#   ViewAside.found(orbit, eyes, spot, most, others)     # where `spot` is next to a head from, or null

# How far off to the side it goes, in radians: as far as there's room for and leaves the spot in the picture, and not at all if not
# even the least does. That much more is seen past a head of what's close to it, in metres.
const MOST := 0.95
const LEAST := 0.2
const PAST_HEAD := 0.55
# The same for whoever sits across a table, who is hidden just as much, and is better seen from between both
const ACROSS := 1.2
const STEP := 0.15
# Where there's no room for that, it's also this much higher up, in radians, or closer, as a share
const HIGHER: Array[float] = [0.0, 0.2, 0.4]
const CLOSER: Array[float] = [1.0, 0.8, 0.65]
# How much worse these are than as much of an angle to the side
const LESS_HIGH := 1.0
const LESS_CLOSE := 1.5
const OTHER_SIDE := 0.05
# How long it looks for a place in a frame, in ms
const LOOKS_FOR := 1.0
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
# How far from the middle of someone's head it looks past it, and from that of a dock's post, which ends this high above the planks, in
# metres. As things, posts begin at the bottom of the sea and end below the water.
const PAST_OTHERS := 0.45
const PAST_POSTS := 0.28
const POSTS_ABOVE := 0.4
# Parts of the way there at which the camera has to have room as well
const ON_THE_WAY: Array[float] = [1.0, 0.7, 0.35]

# What the player does that the camera went aside for, or nothing: &"roast" or &"fish"
var _doing := &""
# Where they were when they last turned the camera themselves meanwhile
var _kept_at := Vector3.INF
# How high up and how far away it was before, if it has to go back there
var _before: Variant = null
var _search: Search

# `things` says what else stands around, see World._things, and `heads` where those of all others are
func update(player: Player, things: Callable, heads: Callable) -> void:
	var orbit := player.orbit
	if not player.is_playing:
		if _doing: orbit.stop_gliding()
		_doing = &""
		_before = null
		_search = null
		return
	var now := _doing_now(player)
	if now or _doing: follow(orbit, now, player.eyes(), _spot.bind(player, now), things, heads)

func follow(orbit: OrbitCamera, now: StringName, eyes: Vector3, spot_of: Callable, things: Callable, heads: Callable) -> void:
	if now != _doing:
		_go_back(orbit)
		if now and not orbit.is_steady and eyes.distance_to(_kept_at) > KEEPS:
			var spot: Variant = spot_of.call()
			if spot != null: _search = Search.new(orbit, eyes, spot, MOST, things.call(), true, heads.call())
		_doing = now
		orbit.forget_turns()
	elif orbit.was_turned:
		_kept_at = eyes
		_search = null
	if _search: _go_on(orbit)

func _go_on(orbit: OrbitCamera) -> void:
	_search.go_on(LOOKS_FOR)
	if not _search.is_over: return
	var to: Variant = _search.best
	_search = null
	if to == null: return
	_before = Vector2(orbit.pitch, orbit.distance)
	orbit.glide_to(to.x, to.y, to.z)

# As high up and as far away as before, but on the side where it is by now
func _go_back(orbit: OrbitCamera) -> void:
	orbit.stop_gliding()
	_search = null
	if _before != null: orbit.glide_to(orbit.yaw, orbit.pitch if orbit.was_turned else _before.x, orbit.distance if orbit.was_zoomed else _before.y)
	_before = null

# While the camera is on its way up from a board, already to where it sees whoever sits across. That way nothing turns.
func see_across(player: Player, friend: Vector3, others: Array[Prop]) -> void:
	var eyes := player.eyes()
	var to: Variant = found(player.orbit, eyes, Vector3(friend.x, eyes.y, friend.z), ACROSS, others, false)
	if to != null: player.orbit.yaw = to.x

static func _doing_now(player: Player) -> StringName:
	if player.me.angler.is_fishing: return &"fish"
	return &"roast" if player.me.skewer.phase == &"roast" else &""

static func _spot(player: Player, doing: StringName) -> Variant:
	if doing == &"fish": return player.me.angler.spot
	var fire := Here.land.fire_near(player.body.x, player.body.z)
	return over_fire(fire, player.body.y) if fire else null

static func over_fire(fire: Point, floor_height: float) -> Vector3: return Vector3(fire.x, floor_height + OVER_FIRE, fire.z)

# Where to look from, as its yaw, how high up and how far away, or null. Only its yaw changes if it's not `free`.
static func found(orbit: OrbitCamera, eyes: Vector3, spot: Vector3, most: float, others: Array[Prop], free := true, heads := PackedVector3Array()) -> Variant:
	var search := Search.new(orbit, eyes, spot, most, others, free, heads)
	search.go_on(INF)
	return search.best

# How far to one side at most, and in which steps, in radians, for whoever has just come
const COMES_FROM := 1.3
const COMES_IN := 0.1
# How much of their first picture something tall may be in front of, as a share of it, and how much more than that every radian
# further around is worth it
const COMES_COVERED := 0.05
const COMES_AROUND := 0.15
# What's lower than this is looked over, in metres, and nothing gets as close as this to the camera without filling the picture
const COMES_OVER := 1.0
const COMES_CLOSE := 0.3
# Things further away than that from all it looks at are in the way of nothing, in metres
const COMES_FAR := 5.0

# From which side to see someone who has just come somewhere, as straight from behind as there's nothing in the way: the first picture was
# the back of a tent for some, or half of it a roof. What counts is all of the picture up to them, and not only the way there. Whoever can
# see the fire in it from about behind them keeps it.
static func on_arrival(orbit: OrbitCamera, eyes: Vector3, behind: float, others: Array[Prop]) -> float:
	var fire := Here.land.fire_near(eyes.x, eyes.z)
	var flames := over_fire(fire, Here.land.floor_height(fire.x, fire.z)) if fire else eyes
	var reach := maxf(orbit.distance, eyes.distance_to(flames)) + COMES_FAR
	var close := others.filter(func(prop: Prop) -> bool: return Vector2(prop.x - eyes.x, prop.z - eyes.z).length() < reach)
	var tall := _tall_around(eyes, orbit.distance + COMES_FAR, close)
	var best := behind
	var least := INF
	var keeps_fire := false
	for i in roundi(COMES_FROM / COMES_IN) + 1:
		for side: float in [1.0, -1.0] if i else [1.0]:
			var way := behind + side * i * COMES_IN
			var at := orbit.place_at(eyes, way)
			if keeps_fire and _beside(orbit, at, eyes, flames) > IN_PICTURE: continue
			var worse := maxf(_covered(orbit, at, eyes, tall) - COMES_COVERED, 0.0) + i * COMES_IN * COMES_AROUND
			if worse >= least or not _has_room(at, eyes, close, Land.NOTHING): continue
			if keeps_fire and not _sees(at, flames, close, Land.NOTHING): continue
			if least == INF: keeps_fire = fire and _beside(orbit, at, eyes, flames) < 1.0 and _sees(at, flames, close, Land.NOTHING)
			least = worse
			best = way
	return best

# What's tall and stands so close to someone that it may be in front of them, each as a box: its place, half its width and depth, and from
# where to where it goes up
static func _tall_around(eyes: Vector3, far: float, others: Array[Prop]) -> Array[Array]:
	var found: Array[Array] = []
	for props: Array[Prop] in [Here.land.props, others]:
		for prop in props:
			if absf(prop.x - eyes.x) > far or absf(prop.z - eyes.z) > far: continue
			var size := _box_of(prop) * prop.scale
			if size.w > COMES_OVER: found.append([prop, Vector2(size.x, size.y), prop.y + size.z, prop.y + size.w])
	return found

# Half its width and depth, and where it begins and ends, before it's as large as its `scale`, or nothing for what's low or thin air
static func _box_of(prop: Prop) -> Vector4:
	match prop.kind:
		&"tent": return Vector4(Surfaces.TENT_HALF, Surfaces.TENT_DEPTH, 0.0, Surfaces.TENT_HEIGHT)
		&"shelter":
			var roof: Dictionary = Shelters.KINDS[prop.shape].roof
			return Vector4(roof.half, roof.depth, 0.0, roof.ridge)
	var branches: Array = [Nature.TREES[prop.kind].crown] if Nature.TREES.has(prop.kind) else Decorations.BRANCHES.get(prop.kind, [])
	if branches: return Vector4(branches[0].x, branches[0].x, branches[0].y, branches[0].z)
	var about: Dictionary = PropKinds.KINDS[prop.kind]
	if not about.snowballs.has("high"): return Vector4.ZERO
	var wide: float = maxf(prop.radius, about.flying.reach) / prop.scale if about.flying else prop.radius / prop.scale
	return Vector4(wide, wide, 0.0, about.snowballs.high)

# How much of the picture is in front of someone's back, as a share of it, where things that hide the same count twice
static func _covered(orbit: OrbitCamera, from: Vector3, eyes: Vector3, tall: Array[Array]) -> float:
	var look := Basis.looking_at(eyes - from)
	var edge := Vector2(_half_wide(orbit), tan(deg_to_rad(orbit.camera.fov / 2.0)))
	var away := from.distance_to(eyes)
	var covered := 0.0
	for one in tall:
		var prop: Prop = one[0]
		if Nature.TREES.has(prop.kind) and OutOfBranches.of_tree(prop).distance_to_go(from, -look.z) <= 0.0: continue
		covered += _covers(Transform3D(Basis(Vector3.UP, prop.rotation), Vector3(prop.x, 0, prop.z)), one, from, look, edge, away)
	return covered

# The share of the picture that the box around a thing takes up, as far as it's closer than they are
static func _covers(place: Transform3D, box: Array, from: Vector3, look: Basis, edge: Vector2, away: float) -> float:
	var low := Vector2.INF
	var high := -Vector2.INF
	var closest := INF
	var furthest := -INF
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for up: float in [box[2], box[3]]:
				var at := (place * Vector3(box[1].x * x, up, box[1].y * z) - from) * look
				var ahead := maxf(-at.z, COMES_CLOSE)
				closest = minf(closest, -at.z)
				furthest = maxf(furthest, -at.z)
				low = low.min(Vector2(at.x, at.y) / ahead)
				high = high.max(Vector2(at.x, at.y) / ahead)
	if closest > away or furthest < 0.0: return 0.0
	var seen := (high.min(edge) - low.max(-edge)).max(Vector2.ZERO)
	return seen.x * seen.y / (edge.x * edge.y * 4.0)

# How far from the middle of the picture a spot is for a camera that looks at `eyes`, where 1 is at its edge
static func _beside(orbit: OrbitCamera, from: Vector3, eyes: Vector3, spot: Vector3) -> float:
	var ahead := from.direction_to(eyes)
	var to := spot - from
	return absf(to.dot(ahead.cross(Vector3.UP).normalized())) / maxf(to.dot(ahead), 0.01) / _half_wide(orbit)

# How far to one side at most, and how much further up, and in which steps, in radians, to look at someone's face: about 45 and 20 degrees
# in all, and less of one with more of the other, as that shows the side of it, or only the forehead
const FRONT_MOST := 0.8
const FRONT_IN := 0.13
const FRONT_HIGHER: Array[float] = [0.0, 0.1, 0.2, 0.3]
# How far from the middle of a fire a face can still be seen past the flames, and how high they are, in metres
const FLAMES_WIDE := 0.8
const FLAMES_HIGH := 1.5

# Where to look for them: how far to the side, in metres, and which part of the way up from their feet to their eyes, which are far up in
# their large heads. Feet, hips, both sides of a jacket, chest, right below their chin, mouth and eyes.
const BODY: Array[Vector2] = [Vector2(0, 0.1), Vector2(0, 0.25), Vector2(-0.16, 0.35), Vector2(0.16, 0.35), Vector2(0, 0.45), Vector2(0, 0.54), Vector2(0, 0.75), Vector2(0, 1)]
# How much worse it is if that's hidden. The face is worth more than all they wear. On phones, where there's little else to see, all of a
# jacket counts.
const HIDDEN: Array[float] = [0.15, 0.25, 0.0, 0.0, 0.4, 2.0, 2.0, 2.0]
const HIDDEN_ON_PHONES: Array[float] = [0.15, 0.4, 0.4, 0.4, 0.4, 2.0, 2.0, 2.0]
# And how much worse another view is than the usual one, for every radian and at all. For legs alone it only goes a little.
const TURNED := 0.5
const UNUSUAL := 0.25
# How finely it looks for what's in front of those, how far from their middle it begins, and how far trees and tables reach at most, in
# metres
const BODY_EVERY := 0.1
const BODY_FROM := 0.25
const WIDEST := 1.4
# Where the two boards to lean on are in shelters, from and to, how thick their seats and tables are, with nothing below, and how close to
# the camera a shelter is seen through, see `see_through.gdshaderinc`, and how far around someone else their body reaches, in metres
const BOARDS: Array[Vector2] = [Vector2(0.67, 0.81), Vector2(0.89, 1.04)]
const SEAT := 0.12
const SEEN_THROUGH := 1.25
const WIDE_AS := 0.35

# From where to see someone, as the yaw and how high up: as `usual` if nothing is in front of their face and little in front of the rest of
# them. Or else from where no fire, tree, table or anyone of `heads` is in front of their face, and as little as possible in front of what
# they wear, not too far from `facing`, where that is. `now`, where the camera is already, is as good as the usual one. The camera turns
# around `eyes`, their own are at `face`, and the feet at `feet`. `hidden` says how bad it is not to see each part of `BODY`.
static func on_them(orbit: OrbitCamera, eyes: Vector3, face: Vector3, feet: Vector3, facing: float, usual: Vector2, others: Array[Prop], heads := PackedVector3Array(), now := Vector2.INF, hidden := HIDDEN) -> Vector2:
	var ways: Array[Vector3] = [Vector3(usual.x, usual.y, 0)]
	var steps := ceili(FRONT_MOST / FRONT_IN)
	for higher in FRONT_HIGHER:
		for i in range(-steps, steps + 1):
			var way := usual.x + i * FRONT_IN
			if (i or higher) and absf(angle_difference(facing, way)) + higher <= FRONT_MOST: ways.append(Vector3(way, usual.y + higher, (absi(i) * FRONT_IN + higher) * TURNED + UNUSUAL + (OTHER_SIDE if i < 0 else 0.0)))
	ways.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	if now != Vector2.INF: ways.push_front(Vector3(now.x, now.y, 0))
	var things := _things_around(eyes, orbit.distance + WIDEST, others)
	var best := usual
	var least := INF
	for way in ways:
		if way.z >= least: break
		var at := orbit.place_at(eyes, way.x, way.y)
		# Trees go where the camera is in them
		var gone := _gone_at(at, face)
		if _is_behind_fire(at, face) or _is_behind_anyone(at, face, heads): continue
		var worse := way.z
		# What counts most first, then most ways are soon out
		for i in range(BODY.size() - 1, -1, -1): if hidden[i] and worse < least and _is_hidden(at, part_of(BODY[i], feet, face, at), things, heads, gone): worse += hidden[i]
		if worse >= least or not _has_room(at, face, others, gone): continue
		least = worse
		best = Vector2(way.x, way.y)
	return best

# Where one of `BODY` is, seen from there
static func part_of(which: Vector2, feet: Vector3, face: Vector3, from: Vector3) -> Vector3:
	return feet.lerp(face, which.y) + Vector3(face.z - from.z, 0, from.x - face.x).normalized() * which.x

static func _is_behind_anyone(from: Vector3, to: Vector3, heads: PackedVector3Array) -> bool:
	for head in heads:
		var near := Geometry3D.get_closest_points_between_segments(from, to, head, Vector3(head.x, minf(head.y, Here.land.floor_height(head.x, head.z, head.y)), head.z))
		if near[0].distance_to(near[1]) < WIDE_AS: return true
	return false

# Everything that far around them that could be in front of them, so that there's little to look at for each way
static func _things_around(at: Vector3, far: float, others: Array[Prop]) -> Array[Prop]:
	var found: Array[Prop] = []
	for props: Array[Prop] in [Here.land.props, others]:
		for prop in props: if absf(prop.x - at.x) < far and absf(prop.z - at.z) < far: found.append(prop)
	for prop in found: if prop.form < 0: Surfaces._look_at(prop)
	return found

# Whether something is between the camera and that part of them
static func _is_hidden(from: Vector3, part: Vector3, things: Array[Prop], heads: PackedVector3Array, gone: Array[Prop]) -> bool:
	if _is_behind_fire(from, part) or _is_behind_anyone(from, part, heads): return true
	var far := from.distance_to(part)
	var begins := part.lerp(from, BODY_FROM / far)
	for i in range(1, ceili(far / LOOKS_EVERY)):
		var at := begins.lerp(from, i * LOOKS_EVERY / far)
		if at.y < Here.land.terrain_height(at.x, at.z): return true
	var way := Vector2(from.x - begins.x, from.z - begins.z)
	var along := way.normalized()
	for prop in things:
		var to := Vector2(prop.x - begins.x, prop.z - begins.z)
		var wide := maxf(maxf(prop.reach, prop.radius), WIDEST * prop.scale)
		var past := absf(to.cross(along))
		if past > wide or prop in gone: continue
		# Only as far as it reaches along the way there
		var half := sqrt(wide * wide - past * past)
		var middle := to.dot(along)
		var before := begins
		for i in range(maxi(0, floori((middle - half) / BODY_EVERY)), ceili(minf(middle + half, way.length()) / BODY_EVERY)):
			var at := begins.lerp(from, i * BODY_EVERY / way.length())
			if at.distance_to(from) > SEEN_THROUGH and _is_in_bench(prop, at) if prop.kind == &"shelter" else SnowballLanding._hits(prop, before.x, before.y, before.z, at.x, at.y, at.z) != &"": return true
			before = at
	return false

# Snowballs fly over what's below a roof
static func _is_in_bench(prop: Prop, at: Vector3) -> bool:
	var x := (at.x - prop.x) / prop.scale
	var z := (at.z - prop.z) / prop.scale
	var up := (at.y - prop.y) / prop.scale
	if up > BOARDS[-1].y: return false
	var high := Shelters.floor_below(prop.shape, x * prop.aside - z * prop.ahead, x * prop.ahead + z * prop.aside)
	if high < Shelters.WALL: return up < high and (up > high - SEAT or high == Shelters.ROUND.stump.height)
	return BOARDS.any(func(board: Vector2) -> bool: return up > board.x and up < board.y)

static func _is_behind_fire(from: Vector3, to: Vector3) -> bool:
	for i in Here.land.fires.size():
		var fire := Here.land.fires[i]
		if not Here.is_lit(i): continue
		var foot := Vector3(fire.x, Here.land.floor_height(fire.x, fire.z), fire.z)
		var near := Geometry3D.get_closest_points_between_segments(from, to, foot, foot + Vector3.UP * FLAMES_HIGH)
		if near[0].distance_to(near[1]) < FLAMES_WIDE: return true
	return false

# Tries one place after the other, the best ones first. That takes a few frames in the middle of trees and tents.
class Search:
	extends RefCounted
	var is_over := false
	var best: Variant = null
	var _orbit: OrbitCamera
	var _eyes: Vector3
	var _spot: Vector3
	var _others: Array[Prop]
	var _heads: PackedVector3Array
	var _posts: PackedVector3Array
	var _from: Vector3
	# Whether something is between it and the player right now: then any way out of there is fine
	var _is_shut_in: bool
	# As the yaw, how high up and how far away, and how much worse it is than what would be best
	var _ways: Array[Vector4] = []
	var _next := 0

	func _init(orbit: OrbitCamera, eyes: Vector3, spot: Vector3, most: float, others: Array[Prop], free: bool, heads: PackedVector3Array) -> void:
		_orbit = orbit
		_eyes = eyes
		_spot = spot
		_others = others
		_heads = heads
		_posts = ViewAside._posts_around(eyes)
		_from = Vector3(orbit.yaw, orbit.pitch, orbit.distance)
		var to := Vector2(spot.x - eyes.x, spot.z - eyes.z)
		var behind := atan2(to.x, to.y) + PI
		var off := angle_difference(behind, orbit.yaw)
		var least := maxf(LEAST, asin(minf(1.0, PAST_HEAD / maxf(to.length(), 0.01))))
		# The side it's on already is the shorter way
		var side := -1.0 if off < 0 else 1.0
		for closer in CLOSER if free else CLOSER.slice(0, 1):
			var away := maxf(orbit.distance * closer, minf(orbit.distance, orbit.closest))
			# As far aside as the picture is wide enough for
			var widest := most
			while widest >= least and ViewAside._across(orbit, to.length(), widest, away) > IN_PICTURE: widest -= 0.05
			# It sees it already
			if closer == 1.0 and widest >= least and absf(off) >= widest:
				_ways.clear()
				break
			for higher in HIGHER if free else HIGHER.slice(0, 1):
				var up := maxf(orbit.pitch, minf(orbit.pitch + higher, OrbitCamera.PITCH_MAX))
				var angle := widest
				while angle >= least and angle > absf(off):
					var worse := most - angle + higher * LESS_HIGH + (1.0 - closer) * LESS_CLOSE
					for one: float in [side, -side]: _ways.append(Vector4(orbit.yaw + angle_difference(orbit.yaw, behind + one * angle), up, away, worse + (0.0 if one == side else OTHER_SIDE)))
					angle -= STEP
		_is_shut_in = not ViewAside._has_room(orbit.place_at(eyes, orbit.yaw), eyes, others, Land.NOTHING)
		_ways.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
		is_over = _ways.is_empty()

	# For about so long, in ms
	func go_on(most: float) -> void:
		var began := Time.get_ticks_usec()
		while not is_over and Time.get_ticks_usec() - began < most * 1000.0:
			var way := _ways[_next % _ways.size()]
			var there := Vector3(way.x, way.y, way.z)
			# Rather where nothing is in the way at all than where a tree has to go for it, see `OutOfBranches`
			if _can_be(there, _next >= _ways.size()): best = there
			_next += 1
			is_over = best != null or _next == _ways.size() * 2

	func _can_be(there: Vector3, through_trees: bool) -> bool:
		for part in ON_THE_WAY:
			if part < 1.0 and _is_shut_in: break
			var way := _from.lerp(there, part)
			var at := _orbit.place_at(_eyes, way.x, way.y, way.z)
			var gone := ViewAside._gone_at(at, _eyes) if through_trees else Land.NOTHING
			if not ViewAside._has_room(at, _eyes, _others, gone): return false
			if part < 1.0: continue
			for head in _heads: if ViewAside._passes(head, at, _spot) or ViewAside._passes(head, at, _eyes): return false
			if ViewAside._is_behind_post(_posts, at, _spot) or not ViewAside._sees(at, _spot, _others, gone): return false
		return true

static func _passes(head: Vector3, from: Vector3, to: Vector3) -> bool: return Geometry3D.get_closest_point_to_segment(head, from, to).distance_to(head) < PAST_OTHERS

# The upper ends of those of docks that may be in the picture
static func _posts_around(eyes: Vector3) -> PackedVector3Array:
	var found := PackedVector3Array()
	for deck in Here.land.decks:
		if deck.kind != &"dock" or Vector2(deck.x - eyes.x, deck.z - eyes.z).length() > deck.length + OrbitCamera.FURTHEST: continue
		for along in deck.posts():
			for side: float in [-1.0, 1.0]:
				var at := deck.beside(deck.rotation, along, side * (deck.half + Deck.POSTS.aside))
				found.append(Vector3(at.x, deck.top + POSTS_ABOVE, at.z))
	return found

static func _is_behind_post(posts: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	var way := Vector2(to.x - from.x, to.z - from.z)
	for post in posts:
		var by := Vector2(post.x - from.x, post.z - from.z)
		var part := clampf(by.dot(way) / maxf(way.length_squared(), 0.01), 0.0, 1.0)
		if (way * part).distance_to(by) < PAST_POSTS and lerpf(from.y, to.y, part) < post.y: return true
	return false

# The trees that go while the camera is there
static func _gone_at(at: Vector3, eyes: Vector3) -> Array[Prop]:
	return Here.land.near(at.x, at.z).filter(func(prop: Prop) -> bool: return Nature.TREES.has(prop.kind) and OutOfBranches.of_tree(prop).distance_to_go(at, at.direction_to(eyes)) <= 0.0)

# How far from the middle of the picture something that far ahead of the player is then, where 1 is at its edge
static func _across(orbit: OrbitCamera, ahead: float, angle: float, away: float) -> float:
	return ahead * sin(angle) / (away + ahead * cos(angle)) / _half_wide(orbit)

# Half the width of the picture a metre ahead of the camera, in metres
static func _half_wide(orbit: OrbitCamera) -> float:
	var size := orbit.get_viewport().get_visible_rect().size
	return tan(deg_to_rad(orbit.camera.fov / 2.0)) * size.x / size.y

# Whether nothing is between the camera and the spot, up to what the spot itself is in or on
static func _sees(from: Vector3, spot: Vector3, others: Array[Prop], gone: Array[Prop]) -> bool:
	var steps := ceili(from.distance_to(spot) / LOOKS_EVERY)
	var before := from
	for i in range(1, steps - 2):
		var at := from.lerp(spot, i / float(steps))
		if SnowballLanding.is_in_the_way(Here.land, before, at, others, gone): return false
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

# Whether nothing would be between the player and a camera there, or around it
static func _has_room(to: Vector3, eyes: Vector3, others: Array[Prop], gone: Array[Prop]) -> bool:
	var steps := ceili(eyes.distance_to(to) / LOOKS_EVERY)
	var before := eyes
	for prop: Prop in Here.land.near(to.x, to.z) + others: if _is_in(prop, to) and not _is_in(prop, eyes) and prop not in gone: return false
	# What they sit at is close to them on every side
	for i in range(2, steps + 2):
		var at := eyes.lerp(to, i / float(steps))
		if at.y < Here.land.terrain_height(at.x, at.z) + ABOVE_GROUND: return false
		if SnowballLanding.is_in_the_way(Here.land, before, at, others, gone): return false
		before = at
	return true
