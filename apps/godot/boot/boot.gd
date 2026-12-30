extends Control
# The first thing the program does: it looks for a newer version, loads it, and begins with that. Whatever goes wrong, it begins with
# what it has. Only downloaded programs have this: pages are always the newest, and Steam and consoles do it themselves.

const Updates := preload("res://boot/updates.gd")
const START := "res://start.tscn"
# Somewhere else to get them from, or `none`. The helpers of a program (`ShaderHelpers`) are told which version that one has.
const FROM := "--updates="
const PACK := "--pack="
# Steam's version only takes some arguments, and none of these. There are no updates either, so nothing of the game can be there too early.
const ARGUMENTS := "res://game/arguments.gd"
# These only try something, and that with the version they came with
const TRYING: Array[String] = ["--server=", "--scene="]
# Tells the game which file it's from, and nothing if that's the program's own: ProgramStart
const META := &"pack"
const GOES: Array[StringName] = [&"ui_accept", &"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_focus_next", &"ui_focus_prev"]
const WEBSITE := "https://pawfire.xyz/download"
# The same as in game/play/ending.gd, which says what it's for
const LOOKS_AFTER := "started() { set -- ${1##*) }; echo ${20}; }; id=$1; since=$(started \"$2\"); n=0; while now=; read -r now 2> /dev/null < /proc/$id/stat; [ \"$since\" ] && [ \"$(started \"$now\")\" = \"$since\" ]; do [ $n = 30 ] && { kill -9 $id; exit; }; n=$((n + 1)); sleep 0.1; done"

# As on the game's loading screen, so that one goes on where this ends: game/ui/loading_screen.gd
const WORDS_AT := 0.86
const WORDS_SIZE := 16
const SMALL := 13
const LINE := 24.0
const FAINT := 0.7
const INK: Array[Color] = [Color("#4a3527"), Color("#f6e9dc")]
const FONT := "res://made/ui/fonts/nunito-latin.woff2"
const WEIGHT := 400
const EMBER: Array[Color] = [Color("#b3491f"), Color("#ff9f70")]
const ROOM := Vector2(18, 9)
const GAP := 10
const RADIUS := 12
# Around the button that a key would press, as in the game: UiTheme
const RING := 3
# Nobody has to read it if there's an answer this soon, in seconds
const SOON := 0.7

var _updates := Updates.new()
var _back: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
var _look := int(_back.get_luminance() < 0.5)
var _paw := _splash()
var _font := FontVariation.new()
var _says := ""
var _more := ""
var _buttons := HBoxContainer.new()
# How much further up everything is in a small window, for the buttons to be in it
var _rise := 0.0
var _is_ending := false

func _ready() -> void:
	get_tree().auto_accept_quit = false
	if OS.has_feature("macos"): _grow()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_font.base_font = load(FONT)
	_font.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHT }
	_font.opentype_features = { TextServerManager.get_primary_interface().name_to_tag("tnum"): 1 }
	_buttons.add_theme_constant_override(&"separation", GAP)
	add_child(_buttons)
	resized.connect(_place)
	var pack := _argument(PACK)
	if pack: ProjectSettings.load_resource_pack(pack)
	elif _looks(): await _update()
	_go.call_deferred()

func _go() -> void: if not _is_ending: get_tree().change_scene_to_file(START)

# When someone closes the window that early, it has to end like the game does later, which can't be used in here: game/play/ending.gd
func _notification(what: int) -> void: if what == NOTIFICATION_WM_CLOSE_REQUEST and not _is_ending: _end()

func _end() -> void:
	_is_ending = true
	var window := get_window()
	# As in WindowMode.put_away
	if OS.get_name() == "Linux" or OS.get_name() == "Windows" and window.mode in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED]: window.mode = Window.MODE_MINIMIZED
	RenderingServer.render_loop_enabled = false
	# What there is of a download goes then
	_updates.is_stopped = true
	await get_tree().process_frame
	var last := WorkerThreadPool.add_task(func() -> void: pass)
	while not WorkerThreadPool.is_task_completed(last): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(last)
	var line := FileAccess.open("/proc/self/stat", FileAccess.READ) if OS.get_name() == "Linux" and DisplayServer.get_name() != "headless" else null
	if line: OS.create_process("/bin/sh", ["-c", LOOKS_AFTER, "sh", str(OS.get_process_id()), line.get_line()])
	get_tree().quit()

# Most Macs have two pixels where others have one, so the window that Godot opens is only half as large there, and all words in it. The game
# sees to that itself once it's there, and keeps it for the next start: UiRoot, WindowMode and ProgramStart.
func _grow() -> void:
	if ProjectSettings.get_setting("display/window/size/window_width_override", 0): return
	var window := get_window()
	window.content_scale_factor = DisplayServer.screen_get_scale()
	window.size = Vector2i(window.size * window.content_scale_factor).min(DisplayServer.screen_get_usable_rect(window.current_screen).size)
	window.move_to_center()

static func _argument(name_: String) -> String:
	var all: PackedStringArray = load(ARGUMENTS).given() if OS.has_feature("steam") else OS.get_cmdline_user_args()
	for argument in all: if argument.begins_with(name_): return argument.trim_prefix(name_)
	return ""

func _looks() -> bool:
	if not OS.has_feature("template") or OS.has_feature("steam") or not _updates.needs: return false
	var from := _argument(FROM)
	if from: _updates.from = from
	return from != "none" if from else not TRYING.any(func(what: String) -> bool: return _argument(what) != "")

func _update() -> void:
	var version := _updates.kept()
	get_tree().create_timer(SOON).timeout.connect(func() -> void: if not _says: _say("Looking for updates"))
	var newest := await _updates.newest(self)
	if newest and newest.build > maxi(_updates.own_build, version.build if version else 0) and _updates.tries_of(newest) < Updates.TRIES:
		if not _updates.fits(newest): await _tell_of_program()
		elif await _bring(newest): version = newest
	_say("Starting the game")
	await get_tree().process_frame
	# It would count as one more start that went wrong
	if _is_ending: return
	while version and not await _updates.use(self, version): version = _updates.kept(version.build)
	if version: Engine.set_meta(META, ProjectSettings.globalize_path(_updates.path_of(version)))
	_updates.tidy(version)

func _bring(version: Updates.Version) -> bool:
	_offer({ "Not now": func() -> void: _updates.is_stopped = true })
	var tells := func() -> void: _say("Downloading the update, %d%%" % floori(100.0 * _updates.loaded / version.size))
	get_tree().process_frame.connect(tells)
	var is_here := await _updates.fetch(self, version)
	get_tree().process_frame.disconnect(tells)
	_offer({})
	return is_here

# A new engine can't come that way
func _tell_of_program() -> void:
	var pressed := [false]
	_say("There's a new Pawfire", "This one can't update itself to it, so please download it again.")
	_offer({
		"Download it": func() -> void:
			OS.shell_open(WEBSITE)
			pressed[0] = true,
		"Not now": func() -> void: pressed[0] = true,
	})
	while not pressed[0]: await get_tree().process_frame
	_offer({})

func _say(what: String, more := "") -> void:
	if what == _says and more == _more: return
	_says = what
	_more = more
	queue_redraw()

# The first one of two is what most want
func _offer(choices: Dictionary[String, Callable]) -> void:
	for old in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for words in choices:
		var button := Button.new()
		button.text = words
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.add_theme_font_override(&"font", _font)
		button.add_theme_font_size_override(&"font_size", WORDS_SIZE)
		var is_main: bool = choices.size() > 1 and words == choices.keys()[0]
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = EMBER[_look] if is_main else Color(INK[_look], 0.08 if state == &"normal" else 0.14)
			if is_main and state != &"normal": box.bg_color = box.bg_color.lerp(INK[_look], 0.1)
			box.set_corner_radius_all(RADIUS)
			box.content_margin_left = ROOM.x
			box.content_margin_right = ROOM.x
			box.content_margin_top = ROOM.y
			box.content_margin_bottom = ROOM.y
			button.add_theme_stylebox_override(state, box)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.border_color = Color(INK[_look], FAINT)
		ring.set_border_width_all(RING)
		ring.set_corner_radius_all(RADIUS + RING * 2)
		ring.set_expand_margin_all(RING * 2)
		button.add_theme_stylebox_override(&"focus", ring)
		for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			button.add_theme_color_override(state, _back if is_main else INK[_look])
		button.pressed.connect(choices[words])
		_buttons.add_child(button)
	_place.call_deferred()

# Keys and controllers go through them. The first press only shows which one it would be: whoever starts the program with a key may have
# pressed it once too often.
func _input(event: InputEvent) -> void:
	if not _buttons.get_child_count() or not event.is_pressed() or event.is_echo(): return
	var pad := event as InputEventJoypadButton
	var focused := get_viewport().gui_get_focus_owner() as Button
	if event.is_action(&"ui_cancel") or pad and pad.button_index == JOY_BUTTON_B: _buttons.get_child(-1).pressed.emit()
	elif not focused and (pad or GOES.any(event.is_action)): _buttons.get_child(0).grab_focus()
	elif focused and pad and pad.button_index == JOY_BUTTON_A: focused.pressed.emit()
	else: return
	get_viewport().set_input_as_handled()

func _place() -> void:
	_buttons.reset_size()
	var under := size.y * WORDS_AT + LINE * (1.5 if _more else 0.7)
	_rise = roundf(maxf(0, under + _buttons.size.y + GAP - size.y)) if _buttons.get_child_count() else 0.0
	_buttons.position = Vector2((size.x - _buttons.size.x) / 2, under - _rise).round()
	queue_redraw()

# The picture that Godot begins with: ProgramStart keeps one of its own
static func _splash() -> Texture2D:
	var path: String = ProjectSettings.get_setting("application/boot_splash/image")
	if path.begins_with("res://"): return load(path)
	var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	return ImageTexture.create_from_image(image) if image else null

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _back)
	# That one is as large as the player has everything
	var paw := _paw.get_size() / get_window().content_scale_factor if _paw else Vector2.ZERO
	if _paw: draw_texture_rect(_paw, Rect2(((size - paw) / 2).round() - Vector2(0, _rise), paw), false)
	var words := roundf(size.y * WORDS_AT) - _rise
	draw_string(_font, Vector2(0, words), _says, HORIZONTAL_ALIGNMENT_CENTER, size.x, WORDS_SIZE, INK[_look])
	if _more: draw_string(_font, Vector2(0, words + LINE), _more, HORIZONTAL_ALIGNMENT_CENTER, size.x, SMALL, Color(INK[_look], FAINT))
