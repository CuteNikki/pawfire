class_name MicrophoneSettings
extends UiView
# Which microphone the player talks into, and whether it hears them. Props: is_off.

# How quickly the bar gets empty again, in bars per second, as there are gaps between words
const FALLS := 1.5

var _is_open := false
var _has_failed := false
var _found: Array = []
var _bar: ProgressBar
var _level := 0.0

func mounted() -> void:
	_found = Ui.game.microphones()
	rerender()

func _exit_tree() -> void: _test(false)

func _test(on: bool) -> void:
	if on == _is_open: return
	_is_open = on
	_level = 0
	if is_instance_valid(_bar): _bar.value = 0
	_has_failed = false
	if not on: Ui.game.try_microphone(false)
	else:
		_has_failed = not await Ui.game.try_microphone(true)
		if _has_failed: _is_open = false
		# Browsers only tell once the player let the game use one
		_found = Ui.game.microphones()
	rerender()

func _process(seconds: float) -> void:
	if not _is_open or not is_instance_valid(_bar): return
	if props.is_off: _test(false)
	_level = maxf(maxf(0, _level - seconds * FALLS), Ui.game.microphone_level())
	_bar.value = _level

func render() -> Variant:
	return H.column([
		H.view(DeviceRow, { &"label": "Microphone", &"setting": &"microphone_id", &"found": _found, &"about": "" if _found else "Start the test below to see the ones you have.", &"is_off": props.is_off }),
		H.line(),
		Rows.wide_row("Microphone test", H.row([
			H.made(H.of(ProgressBar, { &"max_value": 1.0, &"step": 0.0, &"show_percentage": false, &"custom_minimum_size": Vector2(0, 8), &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }), func(bar: ProgressBar) -> void: _bar = bar),
			SettingsPage.small_button("Stop" if _is_open else "Start", func() -> void: _test(not _is_open), { &"disabled": props.is_off }),
		], 12), "There's no microphone, or your %s doesn't let the game use it." % ("browser" if OS.has_feature("web") else "device") if _has_failed else "Talk and watch the bar. The test doesn't send your voice to anyone.", props.is_off),
	], 0)
