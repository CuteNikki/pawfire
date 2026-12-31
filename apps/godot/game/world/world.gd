class_name World
extends Node3D
# The whole 3D world: the island, the player's own character and everyone else's. What goes on there has a part of its own each, see
# below. `Main` makes one, with a `Session`.

# What nobody can tell from every frame is only done this often, in seconds: always, on a screen that shows 60 of them a second
const OFTEN := 1.0 / 75
# The same for small animals, which are quick
const QUITE_OFTEN := 1.0 / 125
# And whether there's anything or anyone to do something with, while there isn't yet
const FINDS := 1.0 / 15
# A frame never counts for more than this, so a pause doesn't end in a leap
const LONGEST_FRAME := 0.05
# How long someone who joins waits for what only camps need, in seconds
const WAITS := 6.0
# How fast a controller turns, tilts and zooms the camera when pushed all the way
const PAD_TURNS := 2.9
const PAD_TILTS := 1.9
const PAD_ZOOMS := 1.3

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

# What goes on in it
var company := Company.new(self)
var news := CampNews.new(self)
var fight := SnowballFight.new(self)
var footfalls := Footfalls.new(self)
var rustling := Rustling.new(self)
var walkers := Walkers.new(self)
var listening := Listening.new(self)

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
		Figure.fineness = value
		if scene: scene.things.set_fineness(value)

# Whether the cursor is there for the board that the player leans over
var _points_at_board := false
# Seconds since everyone last looked around, and since what there is to do was last looked for
var _noticing_owed := OFTEN
var _finding_owed := FINDS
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
	company.wet_rod(me.angler)
	player = Player.new(self)
	view = MenuView.new(self)
	orbit.spun.connect(func(angle: float) -> void: player.yaw += angle)
	orbit.zoomed.connect(view.keep_distance)
	above.resized.connect(view.resize)
	session.make_island = travel
	session.get_ready = get_ready
	session.pose_now = player.pose
	session.heard.connect(news.hear)
	session.stopped.connect(stop)
	session.caught.connect(func(_what: Dictionary, story: String) -> void: me.news = story)
	session.flying_wanted.connect(player.flight.fly)
	session.changed.connect(follow_session)
	Settings.the.changed.connect(_follow_setting)
	table.changed.connect(_show_board)
	table.lifted.connect(func(friend: Vector3) -> void:
		aside.see_across(player, friend, things())
		news.cheer())
	snowballs.thrown.connect(func(at: Vector3) -> void: noises.snow(at, &"throw"))
	snowballs.coming.connect(noises.comes)
	snowballs.hit.connect(fight.hit)
	snowballs.landed.connect(fight.land)
	causes = Causes.new(awareness.happenings, camp_now, everyone)
	causes.surroundings.drop = rustling.drop_leaf
	causes.surroundings.gust_at = Wind.gust_at
	heaven.feet.stepped.connect(footfalls.step)
	heaven.feet.jumped.connect(footfalls.jump)
	heaven.feet.landed.connect(footfalls.come_down)
	heaven.feet.brushed.connect(func(id: Variant, pose: Pose, amount: float) -> void: noises.brush(pose.place(), pose.speed, amount, id == session.you))
	heaven.feet.ground_at = footfalls.ground_below
	noises.ground_at = footfalls.ground_below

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

# Goes to an island, with everything on it. What was there before stays until the new one is there, and also after that if it isn't
# wanted anymore by then.
func travel(size: String, seed_number: int, is_wanted := Callable()) -> void:
	var tell := func(progress: float) -> void: traveled.emit(progress)
	tell.call(0.0)
	var before := scene
	var hurries := before == null
	var land := await Land.found(StringName(size), seed_number, _tell_growing, IslandScene.HURRIES if hurries else Land.WORKS)
	if is_wanted.is_valid() and not is_wanted.call(): return
	var next := IslandScene.new()
	next.visible = false
	add_child(next)
	await next.make(land, lamps, season_seen(), tell, hurries)
	if is_wanted.is_valid() and not is_wanted.call():
		next.queue_free()
		return
	scene = next
	show_animals()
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
	next.nature.stirs.shook.connect(rustling.stir)
	next.nature.slides.slid.connect(rustling.let_snow_go)
	next.nature.slides.landed.connect(rustling.land_snow)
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
			Figure.has_lines = value
			RenderingServer.global_shader_parameter_set("lines", float(value))
		&"animals": show_animals()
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
func show_animals() -> void:
	if not scene: return
	var are_shown: bool = player.is_playing and Settings.of(&"animals")
	scene.creatures.are_shown = are_shown
	scene.things.shows_animals = are_shown
	# Nor does anything move in the bushes
	scene.nature.stirs.are_out = player.is_playing
	scene.nature.slides.are_out = player.is_playing

func follow_session(what: StringName) -> void:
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
	player.water.sinking = -1.0
	player.stop_everything()
	session.respawn()
# { you: { x, z, facing, floor }, others: { id: { x, z } } }, for the map
func whereabouts() -> Dictionary:
	var all := {}
	for id in others: all[id] = { x = others[id].at().x, z = others[id].at().z }
	return { you = { x = player.body.x, z = player.body.z, facing = me.animal.rotation.y, floor = player.body.y }, others = all }
# Marks someone's name for the player, or nobody's with ""
func point_out(id: String) -> void: for one in others: others[one].tag.is_pointed_out = one == id

# Back to the menu, or on the way to another camp
func stop() -> void:
	player.is_playing = false
	show_animals()
	player.flight.phase = &""
	HeldMouse.stop()
	view.forget()
	for part: Object in [me.angler, me.skewer, me.thrower]: part.stop()
	snowballs.clear()
	table.stop()
	player.leave_plans()
	player.neighbors.keeps = false
	company.clear()
	me.animal.has_floatie = false
	me.lamp.on = false
	noises.forget(walkers.own_id)
	me.animal.stop_looping()
	player.neighbors.find()
	player.offers.find()
	stick.is_on = false
	if Here.land: go_home()

# What there is to hit for a part of the year only
func things() -> Array[Prop]:
	if Here.extras: return Here.extras.in_season(StringName(session.season()))
	return Extras.NONE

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
		player.snow.make_or_throw()
		return
	# While the menu is open, its keys aren't for playing as well. That they are let go of is always heard.
	if event is InputEventKey and event.pressed and Ui.root.has_keys(): return
	if event is InputEventKey or event is InputEventJoypadButton:
		if event is InputEventKey and event.pressed and not event.echo and Keys.code_of(event) == Keys.of(&"snowball") and player.is_playing: player.snow.make_or_throw()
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
	company.do_soon(now)
	company.join_paws()
	_notice(seconds)
	_show_me(seconds)
	FrameReport.mark(&"me")
	company.add_waiting()
	FrameReport.mark(&"arrivals")
	company.show(now, seconds)
	FrameReport.mark(&"others")
	company.use_paws(seconds)
	fight.update(seconds)
	far_shadows.update(everyone.values(), me.at())
	FrameReport.mark(&"paws")
	_find_things_to_do(seconds)
	FrameReport.mark(&"find")
	if player.is_playing: session.tell_pose(player.pose())
	if HeldMouse.has_lost_it(get_window()): Ui.root.show_page(&"list")
	view.update(seconds)
	var eyes := view.eyes()
	if not view.is_posing() or not player.is_playing: aside.update(player, things, _heads)
	orbit.follow(eyes, seconds, not player.body.grounded)
	_lean_over(seconds)
	FrameReport.mark(&"camera")
	_place_labels()
	FrameReport.mark(&"labels")
	_show_world(seconds, eyes)
	listening.update(seconds)
	FrameReport.mark(&"sounds")

# Has everyone look around
func _notice(seconds: float) -> void:
	_noticing_owed += seconds
	if _noticing_owed < OFTEN: return
	awareness.update(_noticing_owed, session.now(), everyone, scene.boards.watched_by)
	_noticing_owed = 0.0

func _show_me(seconds: float) -> void:
	me.lamp.reach(seconds, me.has_no_paws())
	me.is_typing = session.typing.is_on
	drowsy.update(player.can_doze(), me.place_kind(), camp_now.lightning)
	player.dozes = drowsy.dozes
	me.update(player.pose(), seconds, session.now(), orbit.yaw)

func _find_things_to_do(seconds: float) -> void:
	_finding_owed += seconds
	# What's there is shown where it is in every picture
	if player.neighbors.closest or player.offers.offer or _finding_owed >= FINDS:
		player.neighbors.find()
		player.offers.find(_finding_owed)
		_finding_owed = 0.0
	player.snow.find(seconds)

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
	me.tag.strength = swimming.left() if player.is_playing and player.water.sinking < 0 and (me.animal.swims() or swimming.time > 0.0) else -1.0
	if player.is_playing and me.tag.has_bubbles() or me.tag.level >= 0 or me.tag.strength >= 0: above.place(me.tag, me.label_spot())
	else: above.hide_label(me.tag)
	# Only what there is to press has to stay off it
	var is_seen: bool = me.animal.visible and player.is_playing and (player.offers.offer or player.neighbors.closest)
	above.head = _head_of(me) if is_seen else Vector3.INF
	var friend: RemoteAvatar = others.get(player.neighbors.closest.get("id", "")) if is_seen else null
	above.friend_head = _head_of(friend) if friend and friend.visible else Vector3.INF
	above.update(orbit.camera)

# Those of all others who are there
func _heads() -> PackedVector3Array: return PackedVector3Array(others.values().filter(func(one: RemoteAvatar) -> bool: return one.visible).map(_head_of))

static func _head_of(one: Avatar) -> Vector3: return one.animal.bone_place(Bones.HEAD) * AboveWorld.HEAD_MIDDLE

func _show_world(seconds: float, eyes: Vector3) -> void:
	_follow_sky()
	walkers.find(seconds)
	FrameReport.mark(&"walkers")
	var camera := orbit.camera
	heaven.update(seconds, eyes, camera)
	FrameReport.mark(&"sky")
	causes.update(seconds, session.now(), scene.things.decorations)
	heaven.feet.follow(walkers.by_id, eyes, seconds, heaven)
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
	scene.nature.update(seconds, walkers.by_id, camera, eyes, heaven.weather_now)
	FrameReport.mark(&"nature")
	var weather := heaven.weather_now
	scene.creatures.season = String(nature)
	scene.creatures.flowers = scene.nature.growing.shared_flowers
	_creatures_owed += seconds
	if _creatures_owed >= QUITE_OFTEN:
		scene.creatures.update(_creatures_owed, walkers.visitors, heaven.dark, maxf(maxf(weather.rain, weather.snow), maxf(weather.snow_cover, heaven.season_now.share_of("winter"))), camera)
		_creatures_owed = 0.0
		walkers.seat_guest(scene.creatures.guest_on())
	FrameReport.mark(&"creatures")
	company.splash(seconds)
	lamps.dark = heaven.dark
	lamps.update(seconds, eyes)
	FrameReport.mark(&"lamps")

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

# Where the player listens from, and where everyone else is, for voices
func places() -> Dictionary:
	var all := {}
	for id in others: all[id] = others[id].at()
	return { ears = me.at(), yaw = orbit.yaw, others = all }
