class_name SettingsPage
extends UiView
# All the settings there are, the same before joining and while playing. Each tab has a class of its own that says what's on it.

var _tab := "Graphics"

func mounted() -> void:
	watch(&"privacy", &"phase", &"account", &"has_pad", &"players")
	watch_settings()
	watch_screen()

func _open(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	var names := ["Graphics", "View", "Audio", "Privacy", "Controls"]
	# Guests have nothing to do with anyone for longer than they play
	if not UiState.the.privacy: names.erase("Privacy")
	if not _tab in names: _tab = names[0]
	var content: Array
	match _tab:
		"Graphics": content = GraphicsSettings.rows()
		"View": content = ViewSettings.rows()
		"Audio": content = AudioSettings.rows()
		"Privacy": content = [H.view(PrivacySettings)]
		"Controls": content = ControlsSettings.rows()
	return Tabs.of(names.map(func(name: String) -> Array: return [name, content if name == _tab else null]), _tab, _open, 24)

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
