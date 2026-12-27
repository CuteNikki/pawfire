class_name AskingDialog
extends UiView
# Asks once more before something is done about someone, or for what it takes: see `asking` in UiState

const HOURS := { 1: "1 hour", 24: "1 day", 168: "7 days", 720: "30 days", null: "For good" }
const QUESTIONS := {
	"block": ["Block", "Block", People.BLOCK_QUESTION],
	"send-out": ["Send out", "Send out", "Send {name} out of your camp? They can come back."],
	"keep-out": ["Keep out", "Keep out", "Send {name} out of your camp for good? You can let them in again under Camp > Kept out. Guests stay out for a day."],
	"appoint": ["Moderator", "Pick", "Have {name} help to look after the whole game? They can warn, kick and ban others then, and go to every camp."],
}

var _asking := {}
var _measure := "warn"
var _reason := "insults"
var _note := ""
var _hours: Variant = 24
var _is_busy := false

func _init() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func mounted() -> void:
	watch(&"asking")
	watch_screen()

func close() -> void: UiState.the.change({ &"asking": {} })

func _input(event: InputEvent) -> void:
	if not UiState.the.asking or not event.is_action_pressed(&"ui_cancel"): return
	get_viewport().set_input_as_handled()
	close()

func _start(asking: Dictionary) -> void:
	_asking = asking
	_measure = asking.get("measure", "warn")
	_reason = asking.get("reason", "insults")
	_note = ""
	_hours = 24
	_is_busy = false
	if not asking:
		Ui.give_back_cursor(self)
		return
	Ui.lend_cursor(self)
	if Ui.device == &"touch": return
	await get_tree().process_frame
	var first := Menu.find_button(self)
	if first: first.grab_focus(Ui.device != &"pad")

func _pick(name: StringName, value: Variant) -> void:
	set(name, value)
	rerender()

func _why() -> Array:
	return [
		Rows.pick_row("Reason", ModerationCalls.REASON_NAMES, Moderation.REASONS, _reason, func(to: String) -> void: _pick(&"_reason", to)),
		Rows.wide_row("What happened", H.of(UiField, { &"shown": _note, &"max_length": Moderation.MAX_NOTE_LENGTH, &"placeholder_text": "Optional", &"accessibility_name": "What happened" }, null, { &"typed": func(text: String) -> void: _note = text })),
	]

func _take_measure() -> void:
	_is_busy = true
	rerender()
	# The lists behind it are read again once it's gone, and have to know of it by then
	await Ui.game.take_measure(_asking.target, _asking.name, { measure = _measure, reason = _reason, note = _note, hours = _hours if Moderation.is_ban(_measure) else null })
	close()

func _ask() -> void:
	match _asking.about:
		"report": Ui.game.report(_asking.id, _asking.name, _reason, _note)
		"block": Ui.game.block_player(_asking.id, _asking.name)
		"send-out": Ui.game.send_out(_asking.id, _asking.name, false)
		"keep-out": Ui.game.send_out(_asking.id, _asking.name, true)
		"appoint": Ui.game.appoint(_asking.id, _asking.name)
	close()

func render() -> Variant:
	var asking := UiState.the.asking
	if asking != _asking: _start(asking)
	if not asking: return null
	var name: String = asking.name
	var title := name
	var content: Array
	var action: String
	var does := _ask
	if asking.about == "measure":
		action = ModerationCalls.MEASURE_NAMES[_measure]
		does = _take_measure
		content = [
			Rows.group("", [
				Rows.pick_row("What", ModerationCalls.MEASURE_NAMES, Moderation.MEASURES, _measure, func(to: String) -> void: _pick(&"_measure", to)),
				Rows.pick_row("How long", HOURS, Moderation.BAN_HOURS, _hours, func(to: Variant) -> void: _pick(&"_hours", to), "", not Moderation.is_ban(_measure)),
			] + _why()),
			H.text("They get to read the reason and what happened, but not who did it.", &"Muted"),
		]
	elif asking.about == "report":
		title = "Report " + name
		action = "Report"
		content = [
			Rows.group("", _why()),
			H.text("%s %s isn't told about it." % ["The moderators also hear what they say now." if _reason == "voice" else "The moderators also get what they wrote last.", name], &"Muted"),
		]
	else:
		var question: Array = QUESTIONS[asking.about]
		title = question[0]
		action = question[1]
		content = [H.text(question[2].replace("{name}", name))]
	var edge := 8.0 if Ui.is_small() else 24.0
	return [
		H.of(ColorRect, { &"color": Color(0, 0, 0, 0.5) }, null, { &"gui_input": func(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed: close() }),
		H.keyed(asking.about, H.of(UiSheet, { &"edges": Ui.safe + Vector4(edge, edge, edge, edge), &"most": Vector2(512, 4096) }, H.panel(&"Menu", H.column([
			H.row([
				H.label(title, &"Title", { &"size_flags_horizontal": H.FILL }),
				H.button("", &"IconButton", close, { &"icon": &"x", &"tooltip_text": "Close", &"least": Vector2(32, 32), &"accessibility_name": "Close" }),
			]),
			UiScroll.around(content),
			H.row([
				H.button("Cancel", &"Outline", close, { &"size_flags_horizontal": H.FILL }),
				H.button(action, &"Danger", does, { &"size_flags_horizontal": H.FILL, &"is_off": _is_busy }),
			]),
		], 16)))),
	]
