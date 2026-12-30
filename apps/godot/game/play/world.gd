class_name World
extends Node3D
# The whole 3D world: the island, the player's own character, and everyone else's (game.ts). `Main` makes one, with a `Session`.

# From this many others on it's a crowd, where names far away would only cover each other
const CROWD := 16
# What nobody can tell from every frame is only done this often, in seconds: always, on a screen that shows 60 of them a second
const OFTEN := 1.0 / 75
# The same for small animals, which are quick
const QUITE_OFTEN := 1.0 / 125
# And whether there's anything or anyone to do something with, while there isn't yet
const FINDS := 1.0 / 15
# A frame never counts for more than this, so a pause doesn't end in a leap
const LONGEST_FRAME := 0.05
# How many ms of a frame there are for making the characters of those who are here already
const ARRIVALS := 4.0
# How long someone who joins waits for what only camps need, in seconds
const WAITS := 6.0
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
# How big a snowball is for the water, where 1 is a character, how much snow falls out of a tree that one hits, and how far below
const SNOW_PLOP := 0.25
# How close to the ground of a puddle one has to end to fall into it, in metres
const SNOW_ON_GROUND := 0.2
# How loud snow lands that slides off a tree by itself, next to a snowball, and from how far away it's heard, in metres
const SLIDES_LOUD := 0.5
const SLIDES_HEARD := 17.0
# How far from its trunk, next to what's in the way there, a snowball still hit a tree, in metres
const BY_TRUNK := 0.3
# How fast a controller turns, tilts and zooms the camera when pushed all the way
const PAD_TURNS := 2.9
const PAD_TILTS := 1.9
const PAD_ZOOMS := 1.3
# After a pat, the other one bows down for so long, in seconds, and a hug waits so long for the other one to join in
const BOWS := 2.75
const HUG_PATIENCE := 1.0
# How long it shows what someone offers, and that an empty hook came up, in seconds
const OFFER_SECONDS := 4.0
# And of what a dice or a coin shows
const ROLL_SECONDS := 5.0
const MISSED_SECONDS := 2.0
# What others do is seen this much later than where they are, in ms
const OTHERS_WAIT := 50.0
# From how far away a paw moves fallen leaves, in metres
const AROUND_PAW := 0.4
# How much of a puddle flies up from a step, a jump and a landing
const PUDDLE_JUMP := 0.3

# How far another island is, from 0 to 1
signal traveled(progress: float)
signal arrived

var session: Session
var above := AboveWorld.new()
var stick := TouchStick.new()
var orbit := OrbitCamera.new()
var aside := ViewAside.new()
var controls: Controls
var me: Avatar
var table: AtTable
var player: Player
var view: MenuView
var others: Dictionary[String, RemoteAvatar] = {}
# Everyone, oneself included
var everyone: Dictionary = {}

var heaven := Heaven.new()
var camp_now := CampNow.new()
var lamps := Lamps.new()
var far_shadows := FarShadows.new()
var scene: IslandScene
var snowballs := Snowballs.new()
var awareness := Awareness.new()
var drowsy := Drowsy.new()
var causes: Causes
var noises := Noises.new()
var ambience := Ambience.new()
# Who talks, if there's anyone to talk to
var voice: Voice:
	set(next):
		voice = next
		voice.places = func() -> Dictionary: return places().others
		voice.channels_changed.connect(func() -> void: UiState.the.change({ &"channels": voice.channels.duplicate(true) }))
		voice.asked.connect(func(is_asking: bool) -> void:
			if is_asking: HeldMouse.lend(voice)
			else: HeldMouse.give_back(voice))
var portraits := Portraits.new()
var finds := FindPictures.new()
var maps := IslandMaps.new()
# How many pixels the 3D picture has in one of the page: lines as thin as on other screens would only flicker on fine ones
var fineness := 1.0:
	set(value):
		fineness = value
		Animal.fineness = value
		if scene: scene.things.set_fineness(value)

# Those who are here but not to be seen yet, the closest first
var _waiting: Array[Dictionary] = []
# What others did, for when they're seen to be there: [at, what to do]
var _soon: Array[Array] = []
# What everyone's feet do, for all that hears or sees it: { at, speed, pose, steps, feet_together } by id
var _walkers := {}
# Those of them who moved in the last frame, and by which id the player is among them
var _walked: Array[Dictionary] = []
var _own_id := ""
var _audible := {}
# Those of everyone, made anew when someone comes or leaves
var _animals: Array[Animal] = []
# The player, and those others who don't only stand around in this frame
var _moved: Array[Avatar] = []
var _visitors: Array[Visitor] = []
var _visitor_of: Dictionary[String, Visitor] = {}
# Who has a butterfly on their head, or null
var _host: Visitor
var _points_at_board := false
# Seconds since everyone last looked around, and since what there is to hear was last looked for
var _noticing_owed := OFTEN
var _finding_owed := FINDS
var _hearing_owed := OFTEN
# Seconds since small animals last moved
var _creatures_owed := 0.0

func _init(its_session: Session) -> void:
	session = its_session
	process_priority = 10
	controls = Controls.new(stick)
	me = Avatar.new(session.look)
	table = AtTable.new(session)
	everyone[""] = me
	for part: Node in [heaven, lamps, me, far_shadows, snowballs, orbit, portraits, finds, maps]: add_child(part)
	lamps.add(me.lamp.light)
	above.add(me.tag)
	above.own = me.tag
	_wet_rod(me.angler)
	player = Player.new(self)
	view = MenuView.new(self)
	orbit.spun.connect(func(angle: float) -> void: player.yaw += angle)
	above.resized.connect(view.resize)
	session.make_island = travel
	session.get_ready = get_ready
	session.pose_now = player.pose
	session.heard.connect(_hear)
	session.stopped.connect(stop)
	session.caught.connect(func(_what: Dictionary, news: String) -> void: me.news = news)
	session.flying_wanted.connect(player.fly)
	session.changed.connect(_follow_session)
	Settings.the.changed.connect(_follow_setting)
	table.changed.connect(_show_board)
	table.lifted.connect(func(friend: Vector3) -> void:
		aside.see_across(player, friend, _things())
		_cheer())
	snowballs.thrown.connect(func(at: Vector3) -> void: noises.snow(at, &"throw"))
	snowballs.coming.connect(noises.comes)
	snowballs.hit.connect(_hit)
	snowballs.landed.connect(_land_snowball)
	causes = Causes.new(awareness.happenings, camp_now, everyone)
	causes.surroundings.drop = _drop_leaf
	causes.surroundings.gust_at = Wind.gust_at
	heaven.feet.stepped.connect(_step)
	heaven.feet.jumped.connect(_jump)
	heaven.feet.landed.connect(_come_down)
	heaven.feet.brushed.connect(func(id: Variant, pose: Pose, amount: float) -> void: noises.brush(pose.place(), pose.speed, amount, id == session.you))
	heaven.feet.ground_at = ground_below
	noises.ground_at = ground_below

func _ready() -> void:
	orbit.camera.make_current()
	get_window().window_input.connect(drowsy.hear)
	for name in Settings.OPTIONS: _follow_setting(name)

# --- Islands

func is_ready() -> bool: return scene != null

# What only camps need. The loading screen waits for it already, but not forever: it appears once it's there then.
func get_ready() -> void:
	await Later.arrives(Later.THINGS, WAITS)
	await BrowserPage.prepare_shaders(season_seen(), &"usual")

# An island still grows once the game has ended. Unlike a function that's written where it's needed, one like this isn't valid anymore then.
func _tell_growing(part: float) -> void: traveled.emit(part * IslandScene.GROWS)

# Goes to an island, with everything on it. What was there before stays until the new one is there.
func travel(size: String, seed_number: int) -> void:
	var tell := func(progress: float) -> void: traveled.emit(progress)
	tell.call(0.0)
	var before := scene
	var hurries := before == null
	var land := await Land.found(StringName(size), seed_number, _tell_growing, IslandScene.HURRIES if hurries else Land.WORKS)
	var next := IslandScene.new()
	next.visible = false
	add_child(next)
	await next.make(land, lamps, season_seen(), tell, hurries)
	scene = next
	_show_animals()
	scene.things.set_fineness(fineness)
	Here.settle(land)
	if before: before.leave()
	next.visible = true
	maps.around = { land = land, maps = next.nature.maps }
	heaven.settle(land, PackedVector3Array(), next.nature.puddles, next.nature.maps)
	heaven.feet.plants = next.nature.growing
	heaven.feet.footprints = next.nature.footprints
	Avatar.puddles = next.nature.puddles
	DroppedStick.puddles = next.nature.puddles
	next.nature.splashes.plopped.connect(noises.plop)
	next.nature.splashes.jumped_in.connect(noises.jump_in)
	next.creatures.took_off.connect(noises.take_off)
	next.nature.stirs.shook.connect(_stir)
	next.nature.slides.slid.connect(_let_snow_go)
	next.nature.slides.landed.connect(_land_snow)
	causes.wildlife.settle(next.creatures, next.nature.growing)
	next.boards.piece_moved.connect(noises.piece)
	table.settle(next.boards)
	if not player.is_playing: go_home()
	arrived.emit()
	_grow(next)

# Plants and grass come up while the player is there already
func _grow(island: IslandScene) -> void:
	await island.grow()
	if island != scene: return
	# Always those of the summer, for them to be at the same spots whatever season someone picked
	heaven.fireflies.settle(island.nature.growing.flowers_in(&"summer"), island.land, island.creatures.obstacles)
	causes.surroundings.know_fireflies(heaven.fireflies.homes, heaven.fireflies.beats, heaven.fireflies.spot)

# To the middle of the island, where the menu shows the player's character
func go_home() -> void:
	var land := Here.land
	player.move_to(Pose.at(Vector3(land.spawn.x, land.floor_height(land.spawn.x, land.spawn.z), land.spawn.z), land.heading))
	me.place(player.pose())
	view.look_at_first()

# Which season the player sees: their own, or the camp's
func season_seen() -> String:
	var own: StringName = Settings.of(&"season")
	if own != &"camp": return String(own)
	return session.season() if session.camp else Season.season_now()

# --- Settings

func _follow_setting(name: StringName) -> void:
	var value: Variant = Settings.of(name)
	match name:
		&"shadows", &"shadow_distance":
			if heaven.has_shadows() != (Settings.of(&"shadows") != &"off"): await BrowserPage.prepare_shaders(season_seen())
			heaven.set_shadows(String(Settings.of(&"shadows")), String(Settings.of(&"shadow_distance")))
			lamps.set_shadows(String(Settings.of(&"shadows")))
		&"lamps": lamps.count = int(String(value))
		&"plants": if scene: scene.nature.plants = value
		&"particles": heaven.particles = Settings.SHARES[value]
		&"clouds": heaven.clouds.shown = value
		&"outlines":
			Animal.has_lines = value
			RenderingServer.global_shader_parameter_set("lines", float(value))
		&"animals": _show_animals()
		&"hears_until": Avatar.hears_until = value
		&"less_motion":
			orbit.is_steady = value
			Reactions.is_calm = value
			WeatherNow.less_motion = value
		&"sensitivity": orbit.sensitivity = value / 100.0
		&"zoom_speed": orbit.zoom_speed = value / 100.0
		&"reverse_look": orbit.is_reversed = value
		&"field_of_view": view.resize()

# None on the home screen, to be seen or heard: they only come out at a camp
func _show_animals() -> void:
	if not scene: return
	var are_shown: bool = player.is_playing and Settings.of(&"animals")
	scene.creatures.are_shown = are_shown
	scene.things.shows_animals = are_shown
	# Nor does anything move in the bushes
	scene.nature.stirs.are_out = player.is_playing
	scene.nature.slides.are_out = player.is_playing

func _follow_session(what: StringName) -> void:
	match what:
		&"look":
			var taller := me.taller()
			me.set_look(session.look)
			# Long ears and tall hats need more room next to the menu
			if me.taller() != taller: view.resize()
		&"lit": for i in Here.land.fires.size() if Here.land else 0: Here.set_lit(i, session.burns(i))

# --- What the player does with the interface

func set_menu_open(on: bool) -> void:
	if on: HeldMouse.lend(self)
	else: HeldMouse.give_back(self)
func picture_of(look: Dictionary, then: Callable) -> Texture2D: return portraits.picture_of(look, then)
func picture_of_find(find: String, is_known: bool, then: Callable) -> Texture2D: return finds.picture_of(find, is_known, then)
func picture_of_island(size: String, seed_number: int, then: Callable) -> Texture2D: return maps.picture_of(size, seed_number, then)
func set_talking(on: bool, channel: StringName) -> void: if bool(voice.channels[channel].get("is_on", false)) != on: voice.toggle(channel)
func microphones() -> Array: return voice.microphones
func try_microphone(on: bool) -> bool: return await voice.try_microphone(on)
func microphone_level() -> float: return voice.my_level()
# Loaded only now, as hardly anyone needs it
func open_benchmark() -> void: load("res://game/benchmark/benchmark.gd").open(self)
func performance() -> Dictionary:
	return {
		fps = Engine.get_frames_per_second(),
		calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		triangles = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		shadow_triangles = RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		memory = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
	}
func set_posing(on: bool) -> void: view.set_posing(on)
func set_menu_size(left: float, bottom: float, top: float) -> void: view.set_covered(left, bottom, top)
func try_floatie(on: bool) -> void: me.animal.try_floatie(on)
func try_light(on: bool) -> void: me.lamp.tried = on
func set_light(on: bool) -> void:
	if not player.is_playing: return
	me.lamp.on = on
	session.set_light(on)
func respawn() -> void:
	player.sinking = -1.0
	session.respawn()
# { you: { x, z, facing, floor }, others: { id: { x, z } } }, for the map
func whereabouts() -> Dictionary:
	var all := {}
	for id in others: all[id] = { x = others[id].at().x, z = others[id].at().z }
	return { you = { x = player.body.x, z = player.body.z, facing = me.animal.rotation.y, floor = player.body.y }, others = all }

# Marks someone's name for the player, or nobody's with ""
func point_out(id: String) -> void: for one in others: others[one].tag.is_pointed_out = one == id

# --- Everyone else

func is_crowded() -> bool: return others.size() >= CROWD

func _add_other(one: Dictionary) -> void:
	if others.has(one.id) or not session.motions.has(one.id): return
	var other := RemoteAvatar.new(one, session.motions[one.id])
	others[one.id] = other
	lamps.add(other.lamp.light)
	everyone[one.id] = other
	add_child(other)
	above.add(other.tag)
	_wet_rod(other.angler)

# What someone's line does to the water
func _wet_rod(angler: Angler) -> void:
	angler.splashed.connect(func(at: Vector3, size: float) -> void: scene.nature.splashes.plop(at.x, at.z, size))
	angler.rippled.connect(func(at: Vector3, wide: float) -> void: scene.nature.splashes.ring(at.x, at.z, wide))
	angler.sprayed.connect(func(at: Vector3, count: int, speed: float) -> void: scene.nature.splashes.spray(at, count, speed))

# `at_once` is for when all of them are gone, as the player is somewhere else
func _remove_other(id: String, at_once := false) -> void:
	_waiting = _waiting.filter(func(one: Dictionary) -> bool: return one.id != id)
	var other: RemoteAvatar = others.get(id)
	if not other: return
	if other.tag.slot: above.hide_label(AboveWorld.neighbor_slot)
	above.take_out(other.tag)
	lamps.remove(other.lamp.light)
	if at_once: other.queue_free()
	else: other.leave()
	others.erase(id)
	everyone.erase(id)
	_animals = []
	_moved.erase(other)
	_forget(id)

func _forget(id: String) -> void:
	_walkers.erase(id)
	_audible.erase(id)
	if _visitor_of.has(id):
		_visitors.erase(_visitor_of[id])
		_visitor_of.erase(id)

func _clear_others() -> void:
	_waiting.clear()
	_soon.clear()
	for id: String in others.keys(): _remove_other(id, true)

# Adds those who were here before the player, as many as there's time for, and at least one
func _add_waiting() -> void:
	var until := ServerClock.here() + ARRIVALS
	while _waiting:
		_add_other(_waiting.pop_front())
		if ServerClock.here() >= until: return

# Others are seen a moment late, so what they do with their paws has to wait for that too
func _for_other(id: String, now: float, run: Callable) -> void:
	if id == session.you: run.call(me)
	else:
		var delay: float = session.motions[id].delay() if session.motions.has(id) else 0.0
		_soon.append([now + delay + OTHERS_WAIT, func() -> void: if others.has(id): run.call(others[id])])

# --- What the server says

func _hear(event: Dictionary, now: float) -> void:
	var id: String = event.id if event.get("id") is String else ""
	var is_me := id == session.you
	match event.type:
		"welcome": _be_welcomed(event)
		"joined":
			_add_other(event.player)
			if others.has(event.player.id): others[event.player.id].come()
			causes.arrive(event.player.id, _vector(event.player.pose), session.now())
		"left": _remove_other(id)
		"table":
			var ends := scene.boards.end_for(session.you, int(event.table), event.state)
			scene.boards.set_table(int(event.table), session.tables[int(event.table)])
			if not event.state.ended: _is_winner = false
			if ends: scene.boards.once_landed(int(event.table), _celebrate.bind(ends, event.state.ended.how))
			table.check(int(event.table), player.body.place())
		"played":
			scene.boards.played(int(event.table), session.tables[int(event.table)])
			table.check(int(event.table), player.body.place())
		"emote":
			if not is_me:
				if others.has(id): others[id].play_later(event, now)
			elif event.emote == "hug": me.animal.play(&"hug", RemoteAvatar.dance_of(event.get("dance")), event.to)
			elif event.get("dance"): me.animal.correct(RemoteAvatar.dance_of(event.dance))
		"look": if others.has(id): others[id].set_look(event.look)
		"floatie": if others.has(id): others[id].animal.has_floatie = event.on
		"light": if others.has(id): others[id].lamp.on = event.on
		"afk": if others.has(id): others[id].tag.is_afk = event.on
		"fishing": _for_other(id, now, func(one: Avatar) -> void:
			if event.at: one.angler.cast(Vector2(event.at.x, event.at.z))
			# What came up already is theirs to keep
			elif one.angler.is_fishing: one.angler.stop())
		"bite": _for_other(id, now, func(one: Avatar) -> void: one.angler.bite())
		"catch": _for_other(id, now, func(one: Avatar) -> void:
			if is_me and not event.catch: me.warn("Too early!", MISSED_SECONDS)
			one.angler.reel(event.catch if event.catch else {}))
		"release": _for_other(id, now, func(one: Avatar) -> void: one.angler.release(Vector2(event.at.x, event.at.z)))
		"snack":
			var with: String = event.other if event.get("other") else ""
			if is_me and with: player.hand_over(with)
			_for_other(id, now, func(one: Avatar) -> void: one.serve(event, everyone.get(with), session.now()))
		"snowball": _for_other(id, now, func(one: Avatar) -> void:
			if event.on: one.thrower.scoop()
			else: one.thrower.stop())
		"throw": _for_other(id, now, func(one: Avatar) -> void:
			one.thrower.throw(atan2(event.velocity.x, event.velocity.z))
			throw(id, _vector(event.from), _vector(event.velocity)))
		"splat": _for_other(id, now, func(_one: Avatar) -> void: _splat(id, event.to))
		"fire":
			var fire: Point = Here.land.fires[int(event.fire)]
			noises.fire(Vector3(fire.x, Here.land.terrain_height(fire.x, fire.z), fire.z), event.lit)
		"offer": _hear_offer(event, now)
		"chat":
			var one: Avatar = everyone.get(id)
			if one and event.get("action"): one.say_action(event.text, session.players.values())
			elif one: one.say(event.text, event.get("to") != null, session.players.values())
		"roll":
			var one: Avatar = everyone.get(id)
			if one: one.tag.tell("Rolled a " + Session.side_of(event) if event.of == "dice" else Session.side_of(event).capitalize(), ROLL_SECONDS)
		"typing": if others.has(id): others[id].is_typing = event.on
		"ghost": player.be_ghost(event.hidden, event.flying)
		"correct": _correct(event)

static func _vector(at: Dictionary) -> Vector3: return Vector3(at.x, at.y, at.z)

func _be_welcomed(event: Dictionary) -> void:
	_clear_others()
	heaven.arrive()
	camp_now.arrive()
	causes.forget_weather()
	for part: Object in [me.angler, me.skewer, me.thrower]: part.stop()
	snowballs.clear()
	everyone.erase(session.was_you)
	everyone.erase("")
	_forget(session.was_you)
	everyone[session.you] = me
	_own_id = session.you
	me.animal.set_who(session.you)
	me.called = session.my_name
	me.tag.is_afk = session.myself().get("afk", false)
	causes.arrive(session.you, _vector(session.players[session.you].pose), session.now())
	_follow_session(&"lit")
	for at in session.tables.size(): scene.boards.set_table(at, session.tables[at])
	# Until the server knows that they are back, the seat belongs to who they were
	if not session.was_you or not event.tables.any(func(state: Dictionary) -> bool: return session.was_you in state.seats): table.forget()
	var before := player.body.place()
	var before_yaw := player.yaw
	player.move_to(Pose.from(session.players[session.you].pose))
	player.is_hidden = session.ghost.hidden
	var here := player.body.place()
	_waiting.assign(event.players.filter(func(one: Dictionary) -> bool: return one.id != session.you))
	_waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return here.distance_squared_to(_vector(a.pose)) < here.distance_squared_to(_vector(b.pose)))
	var was_playing := player.is_playing
	player.is_playing = true
	_show_animals()
	orbit.spins = false
	if not was_playing:
		orbit.pitch = MenuView.PLAY_PITCH
		orbit.distance = MenuView.PLAY_DISTANCE
		orbit.yaw = ViewAside.on_arrival(orbit, player.eyes(), player.yaw + PI, _things())
		orbit.carry(here - before, player.yaw - before_yaw)
	elif here.distance_to(before) > Player.LEAP:
		orbit.yaw = ViewAside.on_arrival(orbit, player.eyes(), player.yaw + PI, _things())
		orbit.snap(player.eyes())
	HeldMouse.start()
	# A press from before joining doesn't count
	controls.take_jump()
	controls.take_sink()
	stick.is_on = true
	view.resize()

func _hear_offer(event: Dictionary, now: float) -> void:
	var giver: Avatar = everyone.get(event.id)
	if not giver or not giver.skewer.offers: return
	awareness.offer(event.id, event.to, Cooking.OFFER_TIME / 1000)
	if event.to == session.you: player.treat = { from = event.id, until = now + Cooking.OFFER_TIME }
	var what := Cooking.describe_snack(giver.skewer.offers, session.now())
	giver.tag.tell(what.left(1).to_upper() + what.substr(1) + "?", OFFER_SECONDS)

func _correct(event: Dictionary) -> void:
	drowsy.stir()
	# Whoever is going under ends up on the beach anyway, and would only start over
	if player.sinking >= 0 and not event.get("by"): return
	var to := Pose.from(event.pose)
	var is_far := Exact.hypot(to.x - player.body.x, to.z - player.body.z) > Player.LEAP
	player.move_to(to)
	table.forget()
	# Unless the server still has them at a table
	table.check(-1, player.body.place())
	if not is_far: return
	# Nobody wants to watch the whole way there
	orbit.snap(player.eyes())
	Sounds.listen(player.body.place(), orbit.yaw)
	noises.arrive(player.body.place(), ground_below(player.body.place()))

# Whoever played hears that it's over, see `Boards.end_for`. Whoever won it with a move is happy about it, once, and not again for
# whatever they want next. That's when both have seen how it ended and look at each other, or right away for those who look around.
func _celebrate(ends: StringName, how: String) -> void:
	Sounds.play(ends)
	_is_winner = ends == &"won" and how == "played"
	if not table.wants_panel: _cheer()
var _is_winner := false

func _cheer() -> void:
	if _is_winner and player.emote_now() == &"sit": player.act(&"cheer")
	_is_winner = false

# Back to the menu, or on the way to another camp
func stop() -> void:
	player.is_playing = false
	_show_animals()
	player.flight = &""
	HeldMouse.stop()
	view.forget()
	for part: Object in [me.angler, me.skewer, me.thrower]: part.stop()
	snowballs.clear()
	table.stop()
	player.leave_plans()
	player.keeps_neighbor = false
	_clear_others()
	me.animal.has_floatie = false
	me.lamp.on = false
	noises.forget(_own_id)
	me.animal.stop_looping()
	player.find_neighbor()
	player.find_offer()
	stick.is_on = false
	if Here.land: go_home()

# --- Snowballs

# What there is to hit for a part of the year only
func _things() -> Array[Prop]:
	if Here.extras: return Here.extras.in_season(StringName(session.season()))
	return Extras.NONE

func throw(id: String, from: Vector3, velocity: Vector3) -> void:
	snowballs.add(id, from, velocity, _things())

func _hit(to: String) -> void:
	session.hit(to)
	_splat(session.you, to)

# Someone's snowball hit someone
func _splat(id: String, to: String) -> void:
	var way := snowballs.end(id)
	var target: Avatar = everyone.get(to)
	if not target: return
	var thrower: Avatar = everyone.get(id, target)
	var animal := target.animal
	animal.pelt(thrower.at())
	if target == me: drowsy.stir()
	for one in animal.snow_off.get_connections(): animal.snow_off.disconnect(one.callable)
	animal.snow_off.connect(func() -> void: heaven.flying.burst(animal.head_top(), 0.8), CONNECT_ONE_SHOT)
	noises.snow(animal.head_top(), &"hits")
	heaven.flying.burst(animal.head_top(), 1.0, way)

func _land_snowball(at: Vector3, on: StringName, way: Vector3) -> void:
	if on == &"water" or Here.land.in_spring(at.x, Here.land.terrain_height(at.x, at.z), at.z) > 0 or (on == &"solid" and at.y < Here.land.terrain_height(at.x, at.z) + SNOW_ON_GROUND and scene.nature.puddles.is_in(at.x, at.z)):
		scene.nature.splashes.plop(at.x, at.z, SNOW_PLOP)
		return
	if scene.things.douse(at) >= 0: noises.hiss(at)
	noises.snow(at, &"breaks")
	heaven.flying.burst(at, 1.0, way)
	var tree := _tree_at(at, on)
	if not tree: return
	heaven.flying.shake_tree(tree, at, heaven.weather_now.snow_cover)
	noises.shake_tree(at)

# The one whose branches or trunk a snowball hit there, or null
func _tree_at(at: Vector3, on: StringName) -> Prop:
	var closest: Prop = null
	var least := INF
	for props: Array[Prop] in [Here.land.near(at.x, at.z), _things()]:
		for prop in props:
			if not Particles.is_shaky(prop.kind): continue
			var away := Vector2(at.x - prop.x, at.z - prop.z).length()
			if away >= least or on == &"solid" and away > prop.radius + BY_TRUNK: continue
			least = away
			closest = prop
	return closest

# --- Feet

# What is below someone's feet, for steps, prints and sounds
func ground_below(at: Vector3) -> StringName:
	return Footing.felt_below(Here.land, at, heaven.weather_now.snow_cover, scene.nature.puddles, heaven.weather_now.snow_blown)

static func _is_in_water(at: Vector3) -> bool:
	# Not on the wet sand right at the edge
	return (at.y < -Footing.AWASH and Here.land.terrain_height(at.x, at.z) < 0) or Here.land.in_spring(at.x, at.y, at.z) > 0

# What the snow lies on that someone feels there, or nothing without any
static func _beneath(at: Vector3, ground: StringName) -> StringName: return Footing.felt_below(Here.land, at, 0.0, null) if ground == &"snow" else &""

func _step(id: Variant, pose: Pose, at: Vector3) -> void:
	var ground := ground_below(at)
	var one: Avatar = everyone.get(id)
	if ground == &"puddle": scene.nature.splashes.puddle(at, minf(0.35, pose.speed / 18))
	# None gets further than those in the water
	if at.distance_to(Sounds.the().ears.position) > Noises.USUAL: return
	var is_me: bool = id == session.you
	noises.step(at, pose.speed, ground, _is_in_water(at), is_me, one != null and one.is_afloat(), Noises.sneaks(is_me) if pose.low else 1.0, _beneath(at, ground))
	_litter(at, ground, pose.speed, is_me, Noises.sneaks(is_me) if pose.low else 1.0)

# The fallen leaves around a paw, unless they are in a puddle or beneath snow
func _litter(at: Vector3, ground: StringName, speed: float, is_me: bool, extra := 1.0) -> void:
	if ground == &"grass" or ground == &"dirt": noises.litter(at, speed, scene.nature.growing.leaves_near(at, AROUND_PAW), heaven.feet.dry, is_me, extra)

# A foot of someone who dances or hops on the spot, or both. What it's on is as high as they are.
func _stamp(id: String, foot: Vector3, both: bool, at: Vector3) -> void:
	foot = Footing.paw_on(Here.land, foot, at)
	var ground := ground_below(foot)
	noises.stamp(foot, both, ground, _is_in_water(foot), id == session.you, _beneath(foot, ground))

func _jump(id: Variant, pose: Pose, from: Vector3) -> void:
	noises.jump(from, _is_in_water(from), id == session.you)
	if scene.nature.puddles.is_in(pose.x, pose.z): scene.nature.splashes.puddle(pose.place(), PUDDLE_JUMP)

func _come_down(id: Variant, pose: Pose, strength: float) -> void:
	var ground := ground_below(pose.place())
	noises.land(pose.place(), pose.speed, strength, ground, _is_in_water(pose.place()), id == session.you, _beneath(pose.place(), ground))
	_litter(pose.place(), ground, pose.speed, id == session.you)
	if ground == &"puddle": scene.nature.splashes.puddle(pose.place(), 0.7 + 0.3 * minf(1.0, strength))

# --- Bushes

# One rustles by itself, for those who look and listen. Birds only fly out of them by day, as they sleep at night.
func _stir(stir: Stirs.Stir, shake: Stirs.Shake) -> void:
	noises.stir(stir.middle, shake)
	if stir.middle.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.shake_off(stir, shake, heaven.weather_now.snow_cover)
	if shake == stir.shakes[0]: causes.stir(stir, shake.from, null)
	if shake != stir.shakes[-1] or not stir.has_bird or camp_now.dark > Flock.BEDTIME.x: return
	var bird := scene.creatures.flush(stir, shake.from)
	if bird: causes.stir(stir, shake.from, bird)

# --- Snow in the trees

# Some of it slides off a pine, and falls into the snow below
func _let_snow_go(tree: Prop, at: Vector3) -> void:
	if at.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.shake_tree(tree, at, heaven.weather_now.snow_cover, true)

func _land_snow(at: Vector3, take: int, higher: float) -> void:
	if at.distance_to(player.eyes()) < Particles.FALLING: heaven.flying.land_snow(at)
	Sounds.play_take(&"snow_hits", take, higher, at, SLIDES_HEARD, SLIDES_LOUD)

# --- Every frame

# While the mouse is held there's no cursor to press anything with. Programs still say that it's in the middle of the window, and
# whatever is shown there would keep it from the camera.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE and HeldMouse.toggle():
		get_viewport().set_input_as_handled()
		return
	if not scene or not event is InputEventMouse or not HeldMouse.is_held() or HeldMouse.points: return
	_unhandled_input(event)
	get_viewport().set_input_as_handled()

# What nobody in the interface wanted
func _unhandled_input(event: InputEvent) -> void:
	if not scene: return
	if event is InputEventMouseButton and event.pressed:
		# A click on the world is for playing on
		if HeldMouse.is_free() and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			HeldMouse.toggle()
			return
		HeldMouse.update()
	if table.leans and table.input(event): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and HeldMouse.is_held() and me.thrower.is_ready:
		player.snowball()
		return
	# While the menu is open, its keys aren't for playing as well. That they are let go of is always heard.
	if event is InputEventKey and event.pressed and Ui.root.has_keys(): return
	if event is InputEventKey or event is InputEventJoypadButton:
		if event is InputEventKey and event.pressed and not event.echo and Keys.code_of(event) == Keys.of(&"snowball") and player.is_playing: player.snowball()
		elif controls.input(event): get_viewport().set_input_as_handled()
		# Not when Escape comes up again, which gave it back
		if event is InputEventKey and event.pressed and not event.echo: HeldMouse.update.call_deferred()
		return
	if not stick.input(event): orbit.input(event)

func _show_board(board: Dictionary) -> void:
	if board.get("turn") == "mine" and UiState.the.board.get("turn") == "theirs": Ui.game.buzz()
	UiState.the.change({ &"board": board })

# Browsers only tell the window that it's not the one in front anymore, and not the program
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if controls: controls.let_go()
			HeldMouse.set_away(true)
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			drowsy.stir()
			HeldMouse.set_away(false)

func _process(delta: float) -> void:
	if not scene: return
	var seconds := minf(LONGEST_FRAME, delta)
	FrameReport.start()
	var now := ServerClock.here()
	SharedTime.follow(session.now(), seconds)
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit: controls.type()
	# Nor does anyone run on who had a key held when they opened it
	elif Ui.root and Ui.root.has_keys(): controls.let_go()
	if player.is_playing: player.walk(seconds)
	FrameReport.mark(&"walk")
	_look(seconds)
	_follow_camp(seconds)
	if _soon: _do_soon(now)
	_join_paws()
	_noticing_owed += seconds
	if _noticing_owed >= OFTEN:
		awareness.update(_noticing_owed, session.now(), everyone, scene.boards.watched_by)
		_noticing_owed = 0.0
	me.lamp.reach(seconds, me.has_no_paws())
	me.is_typing = session.typing.is_on
	drowsy.update(player.can_doze(), me.place_kind(), camp_now.lightning)
	player.dozes = drowsy.dozes
	me.update(player.pose(), seconds, session.now(), orbit.yaw)
	FrameReport.mark(&"me")
	_add_waiting()
	FrameReport.mark(&"arrivals")
	_show_others(now, seconds)
	FrameReport.mark(&"others")
	_use_paws(seconds)
	far_shadows.update(everyone.values(), me.at())
	FrameReport.mark(&"paws")
	# What's there is shown where it is in every picture
	_finding_owed += seconds
	if player.neighbor or player.offer or _finding_owed >= FINDS:
		player.find_neighbor()
		player.find_offer(_finding_owed)
		_finding_owed = 0.0
	player.find_snow(seconds)
	FrameReport.mark(&"find")
	if player.is_playing: session.tell_pose(player.pose())
	if HeldMouse.has_lost_it(get_window()): Ui.root.show_page(&"list")
	view.update(seconds)
	var eyes := view.eyes()
	if not view.is_posing() or not player.is_playing: aside.update(player, _things, _heads)
	orbit.follow(eyes, seconds, not player.body.grounded)
	_lean_over(seconds)
	FrameReport.mark(&"camera")
	_place_labels()
	FrameReport.mark(&"labels")
	_show_world(seconds, eyes)
	_listen(seconds)
	FrameReport.mark(&"sounds")

# Turns and zooms the camera with a controller
func _look(seconds: float) -> void:
	if Pad.mode == &"menu" or table.leans: return
	# Slower close to the middle, to look at something exactly
	var pushed: float = Pad.look.length() * (Settings.of(&"pad_sensitivity") / 100.0) * seconds
	if pushed:
		orbit.turn(Pad.look.x * pushed * PAD_TURNS)
		orbit.tilt(Pad.look.y * pushed * PAD_TILTS)
	# The arrows go through the menu, where the triggers have nothing else to do
	var closer := &"r2" if Pad.mode == &"look" else &"up"
	var further := &"l2" if Pad.mode == &"look" else &"down"
	var zoom := float(Pad.held.get(further, false)) - float(Pad.held.get(closer, false))
	if zoom: orbit.zoom(exp(zoom * PAD_ZOOMS * seconds))

func _do_soon(now: float) -> void:
	var due := _soon.filter(func(one: Array) -> bool: return now >= one[0])
	_soon = _soon.filter(func(one: Array) -> bool: return now < one[0])
	for one: Array in due: one[1].call()

# Brings those who pat or hug together, and ends it once one of them is gone
func _join_paws() -> void:
	player.set_patting(null)
	for one: Avatar in everyone.values():
		var animal := one.animal
		if not Animal.is_touch(animal.emote): continue
		if animal.other == session.you and animal.emote == &"pat": player.set_patting(one)
		var other: Avatar = everyone.get(animal.other)
		if not other or other.at().distance_to(one.at()) > Protocol.TOUCH_REACH: animal.stop_looping()
		elif animal.emote == &"pat":
			var is_mutual: bool = animal.can_pat_back(other.animal) and everyone.get(other.animal.other) == one
			if animal.is_about_to_pat(): animal.reach_for_head(other.animal, is_mutual, _room_to_step(one, other))
			else: animal.reach_for_head(other.animal, is_mutual)
			if animal.emote_seconds < BOWS: other.animal.pat(one.at(), animal.is_patting())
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
	return Movement.free_way(Here.land, body, way.normalized(), Pats.STEPS, Here.extras.in_season(StringName(season_seen())), one.animal.has_floatie) if way else 0.0

# Everyone else where they are, with less care for those who are far away or not in the picture
func _show_others(now: float, seconds: float) -> void:
	var camera := orbit.camera
	var from := camera.global_position
	var crowded := is_crowded()
	Animal.pixel = Animal.usual_pixel * 1080.0 / maxf(1.0, above.size.y) * tan(deg_to_rad(camera.fov / 2)) / tan(deg_to_rad(25.0))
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
	var is_dressing := view.is_dressing()
	_moved = [me]
	for id in others:
		var other := others[id]
		var at := other.at()
		var middle := at + MIDDLE
		var outside := maxf(maxf(left.distance_to(middle), right.distance_to(middle)), maxf(top.distance_to(middle), bottom.distance_to(middle)))
		var is_nameless: bool = hides_all or (hides_most and not session.friend_calls.is_close(id))
		var tag := other.tag
		if tag.is_nameless != is_nameless: tag.is_nameless = is_nameless
		var has_label := other.show_at(time, now, seconds, orbit.yaw, at.distance_to(from), at.distance_to(here), outside <= BODY, outside <= AROUND, crowded)
		if has_label or tag.slot or tag.is_pointed_out: above.place(tag, other.label_spot())
		else: above.hide_label(tag)
		if not other.rests: _moved.append(other)
		# While the player's character poses, nobody stands in front of the camera
		var is_shown := not other.is_away and (not is_dressing or not _is_in_the_way(at, from))
		if other.visible != is_shown:
			other.visible = is_shown
			if _visitor_of.has(id): _visitor_of[id].is_shown = is_shown

func _is_in_the_way(at: Vector3, from: Vector3) -> bool:
	var eyes := player.eyes()
	var chest := Vector3(at.x, eyes.y, at.z)
	var way := eyes - from
	var part := clampf((chest - from).dot(way) / way.length_squared(), 0.0, 1.0)
	return part <= 0.95 and chest.distance_to(from + way * part) <= 0.9

func _use_paws(seconds: float) -> void:
	var time := session.now()
	if _animals.size() != everyone.size():
		_animals = []
		for one: Avatar in everyone.values(): _animals.append(one.animal)
	for one in _moved: one.use_paws(seconds, time, _animals)
	snowballs.update(seconds, session.you, everyone)
	if me.thrower.is_ready and not view.is_posing(): snowballs.preview(player.aimed(), _things())
	else: snowballs.preview({})

# Looks at the board while the player plays
func _lean_over(seconds: float) -> void:
	orbit.gets_closer = table.has_camera
	table.look(seconds, view.is_posing(), orbit.camera)
	if table.needs_cursor != _points_at_board:
		_points_at_board = table.needs_cursor
		if _points_at_board: HeldMouse.lend(table)
		else: HeldMouse.give_back(table)
	if orbit.is_off != table.leans:
		orbit.is_off = table.leans
		stick.is_on = player.is_playing and not table.leans and not view.is_posing()
	me.animal.visible = not table.is_inside

func _place_labels() -> void:
	var swimming := me.animal.swimming
	me.tag.strength = swimming.left() if player.is_playing and player.sinking < 0 and (me.animal.swims() or swimming.time > 0.0) else -1.0
	if player.is_playing and me.tag.has_bubbles() or me.tag.level >= 0 or me.tag.strength >= 0: above.place(me.tag, me.label_spot())
	else: above.hide_label(me.tag)
	# Only what there is to press has to stay off it
	var is_seen: bool = me.animal.visible and player.is_playing and (player.offer or player.neighbor)
	above.head = _head_of(me) if is_seen else Vector3.INF
	var friend: RemoteAvatar = others.get(player.neighbor.get("id", "")) if is_seen else null
	above.friend_head = _head_of(friend) if friend and friend.visible else Vector3.INF
	above.update(orbit.camera)

# Those of all others who are there
func _heads() -> PackedVector3Array: return PackedVector3Array(others.values().filter(func(one: RemoteAvatar) -> bool: return one.visible).map(_head_of))

static func _head_of(one: Avatar) -> Vector3: return one.animal.bone_place(Animal.HEAD) * AboveWorld.HEAD_MIDDLE

# Not where the player sees bare trees
func _drop_leaf(tree: Prop, at: Vector3, nature: StringName, moment: float) -> void:
	if Season.nature_of(heaven.season) == "winter": return
	var random := Rounds.Chance.new(Rounds.seed_of(["looked at", roundi(at.x * 10), roundi(at.z * 10), floori(moment)]))
	heaven.flying.let_go(tree, at, nature, random, moment - SharedTime.exact, true)

func _show_world(seconds: float, eyes: Vector3) -> void:
	_follow_sky()
	_find_walkers(seconds)
	FrameReport.mark(&"walkers")
	var camera := orbit.camera
	heaven.update(seconds, eyes, camera)
	FrameReport.mark(&"sky")
	causes.update(seconds, session.now(), scene.things.decorations)
	heaven.feet.follow(_walkers, eyes, seconds, heaven)
	FrameReport.mark(&"feet")
	var nature := StringName(Season.nature_of(heaven.season))
	if scene.nature.season != nature: scene.nature.season = nature
	if scene.things.season != StringName(heaven.season): scene.things.season = StringName(heaven.season)
	scene.things.rain = heaven.weather_now.rain
	scene.things.snow = heaven.weather_now.snow
	scene.things.update(seconds, camera, eyes, heaven.dark)
	FrameReport.mark(&"things")
	scene.boards.update(seconds, camera, heaven.dark)
	FrameReport.mark(&"boards")
	scene.nature.update(seconds, _walkers, camera, eyes, heaven.weather_now)
	FrameReport.mark(&"nature")
	var weather := heaven.weather_now
	scene.creatures.season = String(nature)
	scene.creatures.flowers = scene.nature.growing.shared_flowers
	_creatures_owed += seconds
	if _creatures_owed >= QUITE_OFTEN:
		scene.creatures.update(_creatures_owed, _visitors, heaven.dark, maxf(maxf(weather.rain, weather.snow), maxf(weather.snow_cover, heaven.season_now.share_of("winter"))), camera)
		_creatures_owed = 0.0
		_seat_guest(scene.creatures.guest_on())
	FrameReport.mark(&"creatures")
	var splashes := scene.nature.splashes
	for one: Avatar in everyone.values():
		if one is RemoteAvatar and one.is_away: continue
		one.skewer.stir(splashes)
		var animal := one.animal
		if animal.sinking() > 0: splashes.struggle(one.at(), animal.sinking(), seconds)
		if animal.swims() and animal.swimming.kicks(): splashes.kick(animal.foot_at(0), seconds)
		if animal.soaked(): splashes.fling(one.at(), animal.soaked(), animal.shaking(), seconds)
	lamps.dark = heaven.dark
	lamps.update(seconds, eyes)
	FrameReport.mark(&"lamps")

# Whoever has a butterfly on their head holds it still
func _seat_guest(host: Visitor) -> void:
	if host == _host: return
	if _host and everyone.has(_host.id): everyone[_host.id].animal.has_guest = false
	if host and everyone.has(host.id): everyone[host.id].animal.has_guest = true
	_host = host

# What it's like at the camp, whatever the player picked for their own eyes, for characters to do the same on every screen
func _follow_camp(seconds: float) -> void:
	if not session.camp: camp_now.imagine(heaven.hour, heaven.season, heaven.weather, seconds)
	elif not camp_now.follow(session.camp, session.now(), seconds): return
	Avatar.rain = camp_now.weather_now.rain
	Avatar.puddles_full = camp_now.puddles()
	Avatar.weather = StringName(camp_now.weather)
	Avatar.hour = camp_now.hour
	Avatar.nature = StringName(camp_now.nature)

func _follow_sky() -> void:
	var own := {}
	var hour: float = Settings.HOURS[Settings.of(&"time")]
	if hour >= 0: own.hour = hour
	elif view.is_posing(): own.hour = MenuView.HOUR
	for part: String in ["weather", "season", "aurora"]:
		var wanted: StringName = Settings.of(StringName(part))
		if wanted != &"camp": own[part] = String(wanted)
	heaven.is_posing = view.is_posing() and not own.has("weather")
	if session.camp:
		heaven.follow({ time = session.camp.time, weather = session.camp.weather, season = session.camp.season }, session.now(), own)
		return
	heaven.now = session.now()
	heaven.hour = own.get("hour", MenuView.HOUR)
	heaven.season = season_seen()
	heaven.weather = own.get("weather", "clear")
	heaven.lightning = {}
	heaven.aurora = "always" if own.get("aurora") == "on" else "none"

func _find_walkers(seconds: float) -> void:
	for walker in _walked: walker.rests = true
	_walked.clear()
	for visitor in _visitors: visitor.still += seconds
	# Someone new counts as well, even if they don't move yet
	var moved: Array = _moved if _walkers.size() == everyone.size() else everyone.values()
	for one: Avatar in moved:
		var id: String = one.id if one is RemoteAvatar else _own_id
		var walker: Dictionary = _walkers.get_or_add(id, { at = Vector3.ZERO, speed = 0.0, pose = one.pose, steps = 0, side = 0, foot = Vector3.ZERO, stamps = 0, changes = -1, rests = false })
		if walker.changes == one.changes: continue
		walker.rests = false
		_walked.append(walker)
		walker.changes = one.changes
		walker.at = one.pose.place()
		walker.speed = one.pose.speed
		var steps := one.animal.steps()
		if steps != walker.steps:
			walker.steps = steps
			walker.side = one.animal.step_side()
			walker.foot = one.animal.foot_at(walker.side)
		if one.animal.stamps() != walker.stamps:
			walker.stamps = one.animal.stamps()
			_stamp(id, one.animal.foot_at(one.animal.stamp_side()), one.animal.stamp_side() == 0, one.pose.place())
		walker.wide = 0.42 if one.is_afloat() else Splashes.WIDE
		if not _visitor_of.has(id):
			_visitor_of[id] = Visitor.new()
			_visitor_of[id].id = id
			_visitors.append(_visitor_of[id])
		var visitor := _visitor_of[id]
		var at := one.at()
		# A head with a paw on it is no place to land either
		var has_moved := visitor.at.distance_squared_to(at) > 0.005 * 0.005 or one.animal.is_patted() or Animal.is_touch(one.animal.emote)
		if has_moved: visitor.still = 0.0
		visitor.at = at
		visitor.head = one.animal.head_top()
		visitor.is_shown = one.visible

# What there is to hear around the player
func _listen(seconds: float) -> void:
	Sounds.listen(me.at(), orbit.yaw)
	_hearing_owed += seconds
	if _hearing_owed < OFTEN: return
	seconds = _hearing_owed
	_hearing_owed = 0.0
	var ears := me.at()
	for id: String in everyone:
		var one: Avatar = everyone[id]
		one.hear_all(ears)
		if voice:
			var heard: Hearing.Heard = voice.heard.get(id)
			one.show_voice(heard.level if heard else -1.0, heard != null and heard.talks, heard != null and heard.is_silenced)
		_audible[id] = one.audible
	noises.update(seconds, _audible, session.you)
	var weather := heaven.weather_now
	ambience.dark = heaven.dark
	ambience.hour = heaven.hour
	ambience.rain = weather.rain
	ambience.snow = weather.snow
	ambience.wind = weather.wind
	ambience.nature = Season.nature_of(heaven.season)
	ambience.lightning = heaven.lightning if weather.is_stormy() else {}
	ambience.fireworks = heaven.fireworks
	ambience.is_home = not player.is_playing
	ambience.flames = scene.things.flames_near(me.at())
	ambience.flies = player.flight != &""
	ambience.roof = Surfaces.roof_above(Here.land, me.at())
	ambience.animals = scene.creatures.are_shown
	ambience.birds = scene.creatures.birds()
	ambience.gulls = scene.creatures.gulls()
	ambience.bee = scene.creatures.bee_near(me.at())
	ambience.update(seconds)

# Where the player listens from, and where everyone else is, for voices
func places() -> Dictionary:
	var all := {}
	for id in others: all[id] = others[id].at()
	return { ears = me.at(), yaw = orbit.yaw, others = all }
