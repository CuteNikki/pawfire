class_name ResetRow
extends UiView
# Sets a whole page back. That can be undone until something on it changes. Props: page: its name, values: what's on it now,
# is_usual, reset(), undo(values).

var _before: Variant = null

func mounted() -> void: watch_screen()

func put_away() -> void: _before = null

static func of_page(page: StringName, name: String) -> Dictionary:
	return H.view(ResetRow, {
		&"page": name, &"values": Settings.page_of(page, Settings.the.values), &"is_usual": Settings.is_usual(page),
		&"reset": func() -> void: Settings.change(Settings.page_of(page, Settings.usual)), &"undo": Settings.change,
	})

func render() -> Variant:
	var can_undo: bool = props.is_usual and _before != null
	var press := func() -> void:
		var before: Variant = _before
		_before = null if can_undo else props.values.duplicate(true)
		if can_undo: props.undo.call(before)
		else: props.reset.call()
		rerender()
	return Rows.group("", [Rows.button_row("Reset " + props.page, "Sets everything on this page back to how it was at first.",
		SettingsPage.small_button(&"undo-2" if can_undo else &"rotate-ccw", "Undo" if can_undo else "Reset", press, { &"is_off": props.is_usual and not can_undo }))])
