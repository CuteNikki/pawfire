class_name LoadingScreen
extends ColorRect
# Lies over everything until there's something to see. The program goes on with the paw it began with, which light rises in as the
# game gets ready. Pages have a loading screen of their own: tools/page/shell.html

# The color until there's an island, and how long that fades, in seconds
const SKY := Color("#cfe9ee")
const FADES := 0.5
const PAW: Texture2D = preload("res://made/ui/paw.png")
const LIT: Texture2D = preload("res://made/ui/paw-lit.png")
# What it's doing is as far down as this, as a part of the height, and how large, in pixels
const WORDS_AT := 0.86
const WORDS_SIZE := 16
# Below that, for when it takes longer, and at the very bottom which build it is
const FIRST_TIME := "This takes longer the first time and after updates."
const SMALL := 13
const LINE := 24.0
const BOTTOM := 20.0
const FAINT := 0.7
# The ink of those words and what's behind them, light and dark: those of tools/page/shell.html
const INK: Array[Color] = [Color("#4a3527"), Color("#f6e9dc")]
const BACK: Array[Color] = [Color(0.996, 0.971, 0.928), Color("#2b2030")]
# The paw that Godot begins with the next time
const FIRST := "user://first-paw.png"
# Which build got as far as the menu the last time, among what the program begins with
const ARRIVED := "pawfire/arrived"
# How quickly the light follows. Nothing is drawn while a shader is prepared or a piece of the island made, so it goes on after that as
# if no more time than this had passed, in seconds, rather than jump.
const RISES := 6.0
const JUMPS := 0.08
# How long it takes to look as it should if the program began with the other colors, as those are from last time, in seconds
const TURNS := 0.3
# How far it is once the game itself is loaded, which start.gd does
const LOADED := 0.35

# Whether it says that it takes longer. Macs draw with Metal, for which the shaders are only made there. All others have them with the
# program, or `ShaderTour` makes them.
var is_first := OS.has_feature("macos") and is_new()
var doing := "Starting the game"
# How far it is, from 0 to 1, and the light on its way there. The game's own screen goes on where that of start.gd was.
static var part := 0.0
static var _light := 0.0
# Which colors the program began with, and how far they have turned into the right ones, from 0 to 1
static var _first_look := int((ProjectSettings.get_setting("application/boot_splash/bg_color") as Color).get_luminance() < 0.5)
static var _turned := 0.0
var has_paw := not OS.has_feature("web")
var _build := Build.read()
var _look := int(_is_dark())

static func _is_dark() -> bool:
	var chosen: StringName = Settings.of(&"theme")
	return DisplayServer.is_dark_mode() if chosen == &"system" else chosen == &"dark"

# Has the program begin the next time as it looks now, and as large
static func keep_look(is_dark: bool, density := 1.0) -> void:
	if not ProgramStart.is_program(): return
	# The exported game only has the picture of project.godot as a file that Godot can read that early
	var paw := PAW.get_image()
	var size := Vector2i((paw.get_size() * density).round())
	if size != paw.get_size(): paw.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
	WholeFile.write(FIRST, paw.save_png_to_buffer())
	ProgramStart.keep({
		"application/boot_splash/bg_color": BACK[int(is_dark)], "application/boot_splash/image": FIRST, "display/window/stretch/scale": density,
	})

# Whether this build was never started here before, and that it was
static func is_new() -> bool: return ProgramStart.kept(ARRIVED, "") != Build.title()
static func has_arrived() -> void: ProgramStart.keep({ ARRIVED: Build.title() })

func _init() -> void:
	# Nobody can press what they can't see yet
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = BACK[_first_look].lerp(BACK[_look], _turned) if has_paw else SKY
	set_process(has_paw)

func _process(seconds: float) -> void:
	seconds = minf(seconds, JUMPS)
	_light = lerpf(_light, part, 1 - exp(-RISES * seconds))
	_turned = minf(_turned + seconds / TURNS, 1.0)
	color = BACK[_first_look].lerp(BACK[_look], _turned)
	queue_redraw()

# What it's doing, and how far everything is, from 0 to 1, which never goes back
func tell(progress: float, what: String) -> void:
	part = maxf(part, progress)
	doing = what

func words() -> String: return "%s, %d%%" % [doing, floori(part * 100)]

func leave() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(self, ^"modulate:a", 0.0, FADES).finished.connect(queue_free)

func _draw() -> void:
	if not has_paw: return
	var paw := PAW.get_size()
	var at := ((size - paw) / 2).round()
	var dark := roundf(paw.y * (1 - _light))
	draw_texture(PAW, at)
	var lit := Rect2(0, dark, paw.x, paw.y - dark)
	if lit.size.y > 0: draw_texture_rect_region(LIT, Rect2(at + lit.position, lit.size), lit)
	# Pages say it themselves
	if OS.has_feature("web"): return
	var line := roundf(size.y * WORDS_AT)
	_say(words(), line, WORDS_SIZE, 1.0)
	if is_first: _say(FIRST_TIME, line + LINE, SMALL, FAINT)
	_say(Build.title(_build), size.y - BOTTOM, SMALL, FAINT)

func _say(words: String, at: float, large: int, strength: float) -> void:
	draw_string(UiFonts.of(&"sans", 400, true), Vector2(0, at), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, large, Color(INK[_first_look].lerp(INK[_look], _turned), strength))
