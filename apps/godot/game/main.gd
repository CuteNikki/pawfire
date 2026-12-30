class_name Main
extends Node
# The whole game: who plays and what the server says (`Session`), what there is to see (`World`), to hear (`Soundscape`) and to
# press (`GameUi`), and how they know of each other.

# Under the menus and above the world: names, what others say, and the stick for fingers
const LABELS_LAYER := 0
const MENU_LAYER := 1
# Above everything, until there's something to see
const CURTAIN_LAYER := 2
# How much of the loading screen's light is that of the shaders, the first time
const SHADERS_PART := 0.9
# The same for the island in pages, as the shaders that are still missing come after it there
const ISLAND_PART := 0.5
# What the loading screen says that it's doing
const SHADERS := "Preparing shaders"
const ISLAND := "Making the island"
const CAMP := "Putting up the camp"
const THINGS := "Unpacking the last things"
const STEAM := "res://game/net/steam/steam_program.gd"

# Null unless Steam has brought this version: game/net/steam
var steam: Node = load(STEAM).new() if OS.has_feature("steam") else null
var session := Session.new(Storage.new(steam.folder() if steam else Storage.USUAL))
var world: World
var soundscape: Soundscape
var music: Music
var bridge: SessionBridge
var ui: GameUi
var grading := Grading.new()
var _curtain := LoadingScreen.new()

# When the program ends, after everything in it
func _exit_tree() -> void: AboveWorld.free_slots()

func _ready() -> void:
	name = "Main"
	get_tree().auto_accept_quit = false
	RenderingServer.set_default_clear_color(LoadingScreen.SKY)
	get_window().window_input.connect(Fingers.count)
	add_child(session)
	if steam:
		add_child(steam)
		steam.start(session)
	Later.arrives(Later.THINGS)
	world = World.new(session)
	soundscape = Soundscape.new(session)
	world.voice = soundscape.voice
	session.year_began.connect(world.heaven.greet)
	add_child(world)
	add_child(grading)
	add_child(soundscape)
	music = Music.new(world, soundscape.voice)
	add_child(music)
	bridge = SessionBridge.new(session)
	Ui.game = PawfireGame.new(session, world)
	ui = GameUi.new()
	_add_layer(LABELS_LAYER, [world.above, world.stick])
	Photo.labels = world.above.get_parent()
	_add_layer(MENU_LAYER, [ui])
	_add_layer(CURTAIN_LAYER, [_curtain])
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.changed.connect(world.stick.look_again)
	add_child(QualityKeeper.new())
	if DiscordStatus.is_possible(): add_child(DiscordStatus.new(session))
	# Lets tests put the player and the camera where they want: tests/puppet.gd
	if "--puppet" in Arguments.given(): add_child(load("res://tests/puppet.gd").new(world))
	if FrameReport.is_wanted(): add_child(FrameReport.new())
	if SoundLog.is_wanted(): add_child(SoundLog.new())
	Settings.the.changed.connect(_follow_setting)
	WindowMode.start(get_window())
	for setting: StringName in [&"display", &"frames", &"resolution", &"sharpness", &"smoothing", &"speakers_id"]: _follow_setting(setting)
	get_window().size_changed.connect(_follow_setting.bind(&"resolution"))
	# The island is made while the browser still compiles what it takes to draw it, so nothing of it may be drawn that early
	get_viewport().disable_3d = OS.has_feature("web") or ShaderTour.is_due()
	Pipelines.prepare(self)
	# That takes much longer than the island
	var shaders := SHADERS_PART if ShaderTour.is_due() else 0.0
	if shaders:
		_curtain.is_first = true
		var tour := ShaderTour.new()
		tour.progressed.connect(func(progress: float) -> void: _curtain.tell(lerpf(LoadingScreen.LOADED, shaders, progress), LoadingScreen.with_share(SHADERS, progress)))
		await tour.run(self)
	var tell := func(progress: float) -> void:
		var doing := LoadingScreen.with_share(ISLAND if progress < IslandScene.SCENERY else CAMP, progress)
		_curtain.tell(lerpf(maxf(LoadingScreen.LOADED, shaders), 1.0, progress), doing)
		BrowserPage.show_progress(progress * ISLAND_PART, doing)
	world.traveled.connect(tell)
	session.start()
	# What the menu shows, until the player goes somewhere else
	if not world.scene: await world.travel(String(session.island.size), int(session.island.seed))
	world.traveled.disconnect(tell)
	# Everything it takes to play, or it would still come while the player does already
	await BrowserPage.prepare_shaders(world.season_seen(), &"usual", true, func(progress: float) -> void:
		BrowserPage.show_progress(lerpf(ISLAND_PART, 1.0, progress), LoadingScreen.with_share(SHADERS, progress)))
	if not Later.is_there(Later.THINGS): BrowserPage.show_progress(1.0, THINGS)
	await Later.arrives(Later.THINGS, World.WAITS)
	get_viewport().disable_3d = false
	# The first pictures take the longest
	for i in 2: await RenderingServer.frame_post_draw
	FrameReport.arrived_after = Time.get_ticks_msec()
	ProgramStart.works()
	print("ARRIVED after %d ms" % FrameReport.arrived_after)
	# What few come by as well, while nothing moves before the first press. Whoever asks last takes over what's left.
	BrowserPage.prepare_shaders(world.season_seen(), &"all")
	await FirstPress.come(self)
	BrowserPage.is_covered = false
	if BrowserPage.preparing: BrowserPage.prepare_shaders(world.season_seen())
	BrowserPage.show_game()
	_curtain.leave()
	music.begin()
	# Whoever hasn't said yet who they are does that first
	session.name_wanted.connect(func() -> void: ui.menu.join(session.target))
	if session.camp_calls.is_invited: ui.menu.join(session.target)

func _add_layer(at: int, parts: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = at
	add_child(layer)
	for part: Control in parts:
		layer.add_child(part)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST: Ending.begin(get_tree())
		NOTIFICATION_WM_WINDOW_FOCUS_IN: FrameLimit.follow(false)
		NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			FrameLimit.follow(true)
			Settings.keep_now()
		NOTIFICATION_EXIT_TREE:
			WindowMode.keep()
			Settings.keep_now()

# Wherever the player is, even while they type
func _input(event: InputEvent) -> void: if WindowMode.input(event): get_viewport().set_input_as_handled()

# With all of its pixels, the island is copied into the finished picture instead of drawn, and the grading reads from it
func _tell_page() -> void: BrowserPage.show_only(get_viewport().scaling_3d_scale != 1.0 and not grading.visible)

func _follow_setting(setting: StringName) -> void:
	match setting:
		&"brightness", &"colors":
			grading.follow()
			_tell_page()
		&"display", &"monitor": WindowMode.follow(get_window())
		&"frames", &"frames_away", &"vsync": FrameLimit.follow(not get_window().has_focus())
		&"smoothing":
			# Some graphics cards finish every shader anew for that
			if world.scene and get_viewport().msaa_3d != Settings.SMOOTHINGS[Settings.of(&"smoothing")]: await BrowserPage.prepare_shaders(world.season_seen())
			get_viewport().msaa_3d = Settings.SMOOTHINGS[Settings.of(&"smoothing")]
		&"speakers_id":
			var speakers: String = Settings.of(&"speakers_id")
			# While they are unplugged, it's whatever the device uses
			var called := speakers if speakers and speakers in AudioServer.get_output_device_list() else "Default"
			if AudioServer.output_device != called: AudioServer.output_device = called
		&"resolution", &"sharpness", &"auto_quality":
			var is_scaled := get_viewport().scaling_3d_scale != 1.0
			if world.scene and is_scaled != (Settings.picture_scale() != 1.0): await BrowserPage.prepare_shaders(world.season_seen())
			get_viewport().scaling_3d_scale = Settings.picture_scale()
			_tell_page()
			# Shapes may be off by as much as a pixel, and these are bigger
			get_viewport().mesh_lod_threshold = 1.0 / minf(1.0, Settings.picture_scale())
			world.fineness = Settings.pixel_density() * Settings.picture_scale()
