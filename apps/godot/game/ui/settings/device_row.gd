class_name DeviceRow
extends UiView
# Picks one of the player's microphones, speakers or controllers, which all have long names. Props: label, setting: which has its id, or is empty
# for whatever the device uses, found: [{ id, name }], about, is_off. `usual` is what comes first instead of that one.

const USUAL := { id = "", name = "Your device's default" }

var _button: UiButton

func mounted() -> void:
	watch_settings()
	watch_screen()

func _options() -> Array:
	var picked := str(Settings.of(props.setting))
	var usual: Dictionary = props.get("usual", USUAL)
	var all: Array = [usual] + props.found
	# Until its name is known, or while it's unplugged
	return all if all.any(func(one: Dictionary) -> bool: return one.id == picked) else [usual, { id = picked, name = "The one you picked" }] + props.found

func _open_list() -> void:
	UiPopover.open(_button, func() -> Variant: return _options().map(func(one: Dictionary) -> Dictionary:
		var pick := func() -> void:
			Settings.change({ props.setting: one.id })
			UiPopover.opened.close()
		return H.button("", &"Item", pick, { &"accessibility_name": one.name, &"seen": one.id == Settings.of(props.setting) }, H.row([H.label(one.name, &"Bold", { &"size_flags_horizontal": H.FILL }), H.icon(&"check", 16, &"primary") if one.id == Settings.of(props.setting) else null]))
	), _button.size.x)

func render() -> Variant:
	var name := ""
	for one: Dictionary in _options(): if one.id == Settings.of(props.setting): name = one.name
	return Rows.wide_row(props.label, H.made(H.button("", &"Outline", _open_list, { &"accessibility_name": "%s: %s" % [props.label, name], &"disabled": props.is_off, &"size_flags_horizontal": H.FILL }, H.row([H.label(name, &"Bold", { &"size_flags_horizontal": H.FILL }), H.icon(&"chevron-down", 16, &"muted-foreground")])), func(button: UiButton) -> void: _button = button),
		props.about, props.is_off)
