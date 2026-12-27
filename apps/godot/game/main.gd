class_name Main
extends Node
# The whole game: who plays and what the server says (`Session`), what there is to see (`World`), to hear (`Soundscape`) and to
# press (`GameUi`), and how they know of each other.

# Under the menus and above the world: names, what others say, and the stick for fingers
const LABELS_LAYER := 0
const MENU_LAYER := 1
# Above everything, until there's something to see
const CURTAIN_LAYER := 2
# The color until there's an island, and how long that fades, in seconds
const SKY := Color("#cfe9ee")
const FADES := 0.5

var session := Session.new()
var world: World
var soundscape: Soundscape
var bridge: SessionBridge
var ui: GameUi
var grading := Grading.new()
var _curtain := ColorRect.new()

func _ready() -> void:
	name = "Main"
	RenderingServer.set_default_clear_color(SKY)
	add_child(session)
	world = World.new(session)
	soundscape = Soundscape.new(session)
	world.voice = soundscape.voice
	add_child(world)
	add_child(grading)
	add_child(soundscape)
	bridge = SessionBridge.new(session)
	Ui.game = PawfireGame.new(session, world)
	ui = GameUi.new()
	_add_layer(LABELS_LAYER, [world.above, world.stick])
	_add_layer(MENU_LAYER, [ui])
	_add_layer(CURTAIN_LAYER, [_curtain])
	# Nobody can press what they can't see yet
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.changed.connect(world.stick.look_again)
	add_child(QualityKeeper.new())
	# Lets tests put the player and the camera where they want: tools/pair.ts
	if "--puppet" in OS.get_cmdline_user_args(): add_child(load("res://tests/puppet.gd").new(world))
	if FrameReport.is_wanted(): add_child(FrameReport.new())
	Settings.the.changed.connect(_follow_setting)
	for setting: StringName in [&"frames", &"resolution"]: _follow_setting(setting)
	get_window().size_changed.connect(_follow_setting.bind(&"resolution"))
	_curtain.color = SKY
	if not OS.has_feature("web"): _show_paw()
	session.start()
	# What the menu shows, until the player goes somewhere else
	if not world.scene: await world.travel(String(session.island.size), int(session.island.seed))
	# The first pictures take the longest
	for i in 2: await RenderingServer.frame_post_draw
	FrameReport.arrived_after = Time.get_ticks_msec()
	print("ARRIVED after %d ms" % FrameReport.arrived_after)
	BrowserPage.show_game()
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_curtain, ^"modulate:a", 0.0, FADES).finished.connect(_curtain.queue_free)

# The program goes on with what it began with. Pages have a loading screen of their own: tools/page/shell.html
func _show_paw() -> void:
	_curtain.color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var paw := TextureRect.new()
	paw.texture = load("res://made/ui/paw.png")
	paw.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_curtain.add_child(paw)
	paw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _add_layer(at: int, parts: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = at
	add_child(layer)
	for part: Control in parts:
		layer.add_child(part)
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _follow_setting(setting: StringName) -> void:
	match setting:
		&"brightness", &"colors": grading.follow()
		&"frames":
			var limit: StringName = Settings.of(&"frames")
			Engine.max_fps = 0 if limit == &"all" else int(String(limit))
		&"resolution":
			# On screens with very fine pixels, twice as many as the page has are enough
			var density := maxf(1.0, get_window().content_scale_factor)
			var scale: float = minf(1.0, 2.0 / density) * Settings.RESOLUTIONS[Settings.of(&"resolution")]
			get_viewport().scaling_3d_scale = scale
			world.fineness = density * scale
