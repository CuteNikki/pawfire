class_name InviteRow
extends UiView
# The code of a camp, and an address that leads there. Props: code, and for its owner also own: what the camp is called

# How long it says so after copying, in seconds
const COPIED := 2.0

var _is_copied := false

func mounted() -> void: watch_screen()

func _copy() -> void:
	DisplayServer.clipboard_set(Ui.game.invite_to(props.code))
	_is_copied = true
	rerender()
	await get_tree().create_timer(COPIED).timeout
	_is_copied = false
	rerender()

func _ask() -> void: UiState.the.change({ &"asking": { about = "new-code", id = props.code, name = props.own } })

func render() -> Variant:
	const LEAST := Vector2(140, 32)
	return Rows.group("", [Rows.wide_row("Code", H.row([
		H.label(props.code, &"Lead", { &"size_flags_horizontal": H.FILL }),
		H.button("Copied" if _is_copied else "Copy invite", &"Outline", _copy, { &"icon": &"check" if _is_copied else &"copy", &"least": LEAST }),
	], 12), "To join with it, or with the link in the invite."),
		Rows.button_row("Replace code", "The old one stops working.", H.button("New code", &"Outline", _ask, { &"icon": &"refresh-cw", &"least": LEAST })) if props.get("own") else null,
	])
