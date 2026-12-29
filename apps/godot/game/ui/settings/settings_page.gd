class_name SettingsPage
extends UiView
# All the settings there are, the same before joining and while playing. Each tab has a class of its own that says what's on it.

const FIRST := "Graphics"

var _tab := FIRST

func mounted() -> void:
	watch(&"privacy", &"phase", &"account", &"has_pad", &"players")
	watch_settings()
	watch_screen()

func open(tab: String) -> void:
	_tab = tab
	rerender()

# The next time it opens with the first one again
func put_away() -> void: _tab = FIRST

func render() -> Variant:
	var names := [FIRST, "View", "Audio", "Privacy", "Controls"]
	# Guests have nothing to do with anyone for longer than they play
	if not UiState.the.privacy: names.erase("Privacy")
	if not _tab in names: _tab = names[0]
	return Tabs.of(names.map(func(name: String) -> Array: return [name, _content(name) if name == _tab else null]), _tab, open, 24, false, _content)

static func _content(tab: String) -> Array:
	match tab:
		"View": return ViewSettings.rows()
		"Audio": return AudioSettings.rows()
		"Privacy": return [H.view(PrivacySettings)]
		"Controls": return ControlsSettings.rows()
	return GraphicsSettings.rows()

# --- For all of them

# Changes one setting to what's picked
static func into(name: StringName) -> Callable: return func(value: Variant) -> void: Settings.change({ name: value })

static func pick(label: String, name: StringName, names: Dictionary, about := "", is_off := false, on_change := Callable()) -> Dictionary:
	return Rows.pick_row(label, names, names.keys(), Settings.of(name), on_change if on_change.is_valid() else into(name), about, is_off)

static func switch(label: String, name: StringName, about := "", is_off := false) -> Dictionary:
	return Rows.switch_row(label, Settings.of(name), into(name), about, is_off)

# `sign` goes after the number
static func slide(label: String, name: StringName, limits: Dictionary, sign: String, about := "", more := {}) -> Dictionary:
	var value: int = Settings.of(name)
	return Rows.slider_row(label, value, limits, "%d%s" % [value, sign], func(next: float) -> void: Settings.change({ name: int(next) }), { &"about": about }.merged(more))

static func note(text: String) -> Dictionary: return H.text(text, &"Muted")
static func small_button(words: String, on_press: Callable, set_on := {}) -> Dictionary:
	return H.button(words, &"Outline", on_press, { &"least": Vector2(72, 32), &"size_flags_vertical": H.MIDDLE }.merged(set_on, true))
