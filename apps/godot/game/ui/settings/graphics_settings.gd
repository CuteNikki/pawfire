class_name GraphicsSettings
# How much there is to draw, and how well. Changes show right away, behind whatever this is in.

const SETS := "Sets all the details below at once."
const ABOUT := {
	&"auto": "Changes the details below as you play, so the game runs smoothly.", &"low": SETS, &"medium": SETS, &"high": SETS,
	&"custom": "You picked the details below yourself.",
}
const AMOUNTS := { &"few": "Few", &"some": "Some", &"all": "All" }

# Whoever picks any of it themselves keeps it that way
static func _choose(name: StringName) -> Callable: return func(value: Variant) -> void: Settings.change({ &"auto_quality": false, name: value })

static func _pick_quality(picked: StringName) -> void:
	if picked != &"auto":
		Settings.change({ &"auto_quality": false }.merged(Settings.qualities[picked]))
		return
	# From the best there is on their device, and down from there if that's too much
	var level := 0
	for i in Settings.levels.size(): if Settings.GRAPHICS.all(func(name: StringName) -> bool: return Settings.usual[name] == Settings.levels[i][name]): level = i
	Settings.change({ &"auto_quality": true }.merged(Settings.levels[level]))

static func _detail(label: String, name: StringName, names: Dictionary, about: String, is_off := false) -> Dictionary: return SettingsPage.pick(label, name, names, about, is_off, _choose(name))
static func _switch(label: String, name: StringName, about := "") -> Dictionary: return Rows.switch_row(label, Settings.of(name), _choose(name), about)

const COOLER := "A lower one keeps your computer cooler and quieter."
const LIMITS := { &"30": "30", &"60": "60", &"120": "120", &"144": "144", &"165": "165", &"240": "240", &"360": "360", &"all": "None" }

# What only programs can do something about
static func _screen() -> Dictionary:
	var screens := { "": "Automatic" }
	for i in DisplayServer.get_screen_count(): screens[str(i + 1)] = "Screen %d" % (i + 1)
	var rate := roundi(DisplayServer.screen_get_refresh_rate())
	var is_waiting: bool = Settings.of(&"vsync") != &"off"
	var most := "On never shows more than the %d frames of your screen." % rate if rate > 0 else "On never shows more frames than your screen can."
	return Rows.group("Screen", [
		SettingsPage.pick("Display", &"display", { &"window": "Window", &"borderless": "Borderless", &"exclusive": "Fullscreen" }, "Borderless covers the screen, too, and is quicker to switch away from. %s goes back and forth." % WindowMode.key_name()),
		SettingsPage.pick("Monitor", &"monitor", screens, "Which one the game is on.") if WindowMode.can_pick_screen() else null,
		SettingsPage.pick("VSync", &"vsync", { &"on": "On", &"adaptive": "Adaptive", &"off": "Off" }, most + " Off reacts quicker, but the picture can tear."),
		_limit("VSync also limits it, so turn that off to go higher." if is_waiting else COOLER),
		_limit_away(),
	])

static func _limit(about: String) -> Dictionary: return SettingsPage.pick("Frame rate limit", &"frames", LIMITS, about)
static func _limit_away() -> Dictionary: return SettingsPage.pick("Limit in the background", &"frames_away", { &"30": "30", &"60": "60", &"all": "None" }, "While you are in another window.")

# Browsers never show more frames than the screen. An iPad says that it's a computer.
static func _limits_in_browser() -> Array:
	if not Ui.is_coarse: return [_limit("Your browser never shows more than your screen can. " + COOLER), _limit_away()]
	return [SettingsPage.pick("Frame rate limit", &"frames", { &"30": "30", &"60": "60", &"120": "120", &"all": "None" }, "A lower one saves battery.")]

static func rows() -> Array:
	var made_of := Settings.quality()
	var quality: StringName = &"auto" if Settings.of(&"auto_quality") else made_of if made_of else &"custom"
	return [
		Rows.group("", [
			Rows.pick_row("Quality", { &"auto": "Auto", &"low": "Low", &"medium": "Medium", &"high": "High" }, [&"auto", &"low", &"medium", &"high"], quality, _pick_quality, ABOUT[quality]),
			_limits_in_browser() if not WindowMode.can_change() else null,
			SettingsPage.pick("Show performance", &"performance", { &"off": "Off", &"fps": "FPS", &"line": "Line", &"small": "Small", &"all": "Details" }, "Counts your frames per second. The larger ones also tell how busy and how hot your computer is." if Computer.can_tell() else "Counts your frames per second. The larger ones tell more."),
			Rows.button_row("Benchmark", "Tests how well the game runs on your device. You leave the camp for it.", SettingsPage.small_button(&"play", "Open", Ui.game.open_benchmark)),
		]),
		_screen() if WindowMode.can_change() else null,
		Rows.group("Details", [
			_detail("Resolution", &"resolution", { &"half": "50%", &"most": "75%", &"full": "100%", &"extra": "150%" }, "Lower is less sharp, but runs faster."),
			_detail("Smooth edges", &"smoothing", { &"off": "Off", &"2": "2x", &"4": "4x", &"8": "8x" }, "Anti-aliasing, which keeps edges from looking like stairs."),
			_detail("Lantern lights", &"lamps", { &"1": "1", &"4": "4", &"8": "8", &"12": "12" }, "How many lanterns and torches light up their surroundings."),
			_detail("Shadows", &"shadows", { &"off": "Off", &"static": "Static", &"simple": "Simple", &"fine": "Fine" }, "Static leaves out everyone and everything that moves."),
			_detail("Shadow distance", &"shadow_distance", { &"near": "Near", &"usual": "Normal", &"far": "Far" }, "How far away from you there are shadows.", Settings.of(&"shadows") == &"off"),
			_detail("Plants", &"plants", AMOUNTS, "Grass, flowers and bushes."),
			_detail("Particles", &"particles", AMOUNTS, "Rain, snow, sparks and other small things in the air."),
			_switch("Clouds", &"clouds"),
			_switch("Outlines", &"outlines", "The dark lines around characters and things."),
			_switch("Animals", &"animals", "Birds, butterflies and other small ones. Players are always there."),
		]),
		ResetRow.of_page(&"graphics", "Graphics"),
		SettingsPage.note(Build.title()),
	]
