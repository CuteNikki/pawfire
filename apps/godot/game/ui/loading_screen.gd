class_name LoadingScreen
extends ColorRect
# Lies over everything until there's something to see. The program goes on with the paw it began with, which light rises in as the
# game gets ready. Pages have a loading screen of their own: tools/page/shell.html

# The color until there's an island, and how long that fades, in seconds
const SKY := Color("#cfe9ee")
const FADES := 0.5
const PAW: Array[Texture2D] = [preload("res://made/ui/paw.png"), preload("res://made/ui/paw-dark.png")]
const LIT: Array[Texture2D] = [preload("res://made/ui/paw-lit.png"), preload("res://made/ui/paw-lit-dark.png")]
# Where the words are, as a part of the height, for when it takes longer
const WORDS := "Getting everything ready. This takes longer the first time."
const WORDS_AT := 0.86
const WORDS_SIZE := 16
# The ink of those words and what's behind them, light and dark: those of tools/page/shell.html
const INK: Array[Color] = [Color("#4a3527"), Color("#f6e9dc")]
const BACK: Array[Color] = [Color(0.996, 0.971, 0.928), Color("#2b2030")]
# What Godot's own first picture goes by the next time, as it's there before any script: project.godot names this file
const LOOK := "user://first_picture.cfg"
# How quickly the light follows
const RISES := 6.0

# Whether it says that it takes longer
var has_words := false
# How far it is, from 0 to 1
var part := 0.0
var has_paw := not OS.has_feature("web") or ShaderTour.is_due()
var _light := 0.0
var _look := int(_is_dark())

static func _is_dark() -> bool:
	var chosen: StringName = Settings.of(&"theme")
	return DisplayServer.is_dark_mode() if chosen == &"system" else chosen == &"dark"

# Has the program begin the next time as it looks now
static func keep_look(is_dark: bool) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless": return
	var file := ConfigFile.new()
	file.set_value("application", "boot_splash/bg_color", BACK[int(is_dark)])
	file.set_value("application", "boot_splash/image", PAW[int(is_dark)].resource_path)
	if FileAccess.get_file_as_string(LOOK).strip_edges() != file.encode_to_text().strip_edges(): file.save(LOOK)

func _init() -> void:
	# Nobody can press what they can't see yet
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = BACK[_look] if has_paw else SKY
	set_process(has_paw)

func _process(seconds: float) -> void:
	_light = lerpf(_light, part, 1 - exp(-RISES * seconds))
	queue_redraw()

func leave() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(self, ^"modulate:a", 0.0, FADES).finished.connect(queue_free)

func _draw() -> void:
	if not has_paw: return
	var paw := PAW[_look].get_size()
	var at := ((size - paw) / 2).round()
	var dark := roundf(paw.y * (1 - _light))
	draw_texture(PAW[_look], at)
	var lit := Rect2(0, dark, paw.x, paw.y - dark)
	if lit.size.y > 0: draw_texture_rect_region(LIT[_look], Rect2(at + lit.position, lit.size), lit)
	if has_words: draw_string(get_theme_default_font(), Vector2(0, roundf(size.y * WORDS_AT)), WORDS, HORIZONTAL_ALIGNMENT_CENTER, size.x, WORDS_SIZE, INK[_look])
