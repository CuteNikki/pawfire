class_name PartyList
extends UiView
# Who else is in the party, and who of them talks, as they may be anywhere

const WIDEST := 120.0

func mounted() -> void:
	watch(&"party")
	watch_screen()

# Bits of a name would stick out next to the list of players that lies over it. All others stay as they are, where they are.
func _process(_seconds: float) -> void:
	if not UiPopover.opened and not _is_covered or get_child_count() == 0: return
	_is_covered = UiPopover.opened != null
	for row: Control in get_child(0).get_children(): row.modulate.a = 0.0 if _is_covered and UiPopover.opened.covers(row) else 1.0
var _is_covered := false

func _member(one: Dictionary) -> Dictionary:
	# On phones there's chat next to it
	var is_short := Ui.device == &"touch" and Ui.size.x < 640
	const PICTURE := 24.0
	var name := H.label(one.name, &"OnTag", { &"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS })
	var wide := UiFonts.of(&"sans", 700).get_string_size(one.name, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(UiTheme.TEXT * Ui.text_scale)).x
	name.set[&"custom_minimum_size"] = Vector2(minf(ceilf(wide) + 1, WIDEST), 0)
	return H.keyed(one.id, H.row([
		H.of(MicrophoneSign, { &"id": one.id }),
		H.panel(&"TagTiny" if is_short else &"TagSnug", H.row([name if not is_short else null, LookPicture.of(one.look, PICTURE)], 6), { &"modulate": Color(1, 1, 1, 1.0 if one.isOnline else 0.5), &"tooltip_text": one.name }),
	], 4, { &"size_flags_horizontal": Control.SIZE_SHRINK_END }))

func render() -> Variant:
	var others := UiState.the.party_others()
	return H.column(others.map(_member), 4) if others else null
