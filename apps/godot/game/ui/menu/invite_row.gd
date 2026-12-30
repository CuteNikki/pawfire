class_name InviteRow
extends UiView
# The code of a camp, and an address that leads there. Props: code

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

func render() -> Variant:
	return Rows.group("", [Rows.wide_row("Code", H.row([
		H.label(props.code, &"Lead", { &"size_flags_horizontal": H.FILL }),
		H.button("Copied" if _is_copied else "Copy invite", &"Outline", _copy, { &"icon": &"check" if _is_copied else &"copy", &"least": Vector2(140, 32) }),
	], 12), "To join with it, or with the link in the invite.")])
