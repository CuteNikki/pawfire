class_name AskingDialog
extends UiView
# Asks once more before something is done about someone, or for what it takes: see `asking` in UiState

const HOURS := { 1: "1 hour", 24: "1 day", 168: "7 days", 720: "30 days", null: "For good" }
# Where it starts for whoever has no mouse, if nothing may happen by accident
const START := &"start"
# How large whoever is to look after the whole game is shown
const PICTURE := 56.0
# And everyone else, which is as high as the title
const FACE := 32.0
const MAKE_CAMP_MODERATOR := "Make {name} a camp moderator of {camp}? Only at {camp}, they can send visitors out and keep them out, and change its name, tags, time, weather and season. They can do nothing at other camps."
# The title, what the button says with its icon, and the question
const QUESTIONS := {
	"block": ["Block", "Block", &"ban", People.BLOCK_QUESTION],
	"send-out": ["Send out", "Send out", &"door-open", "Send {name} out of {camp}? They can come back."],
	"keep-out": ["Keep out", "Keep out", &"door-closed", "Send {name} out of {camp} for good? You can let them in again under Camp > People. Guests stay out for a day."],
	"camp-moderator": ["Camp moderator", "Make camp moderator", &"tent-tree", MAKE_CAMP_MODERATOR],
	"drop-camp-moderator": ["Camp moderator", "Remove", &"user-minus", "Remove {name} as a camp moderator of {camp}? To pick them again, both of you have to be there."],
	"new-code": ["New code", "Get new code", &"refresh-cw", "Get a new code for {name}? The old code and old invite links stop working. Whoever is at the camp stays."],
	"stop-helping": ["Camp moderator", "Stop", &"user-minus", "Stop being a camp moderator of {name}? Only its owner can pick you again."],
}

var _asking := {}
# What they were on before it was asked
var _before: Control
var _measure := "warn"
var _reason := "insults"
var _note := ""
var _hours: Variant = 24
var _is_busy := false
# What went wrong, if it can be tried again right here
var _problem := ""
# What whoever it's about looks like, also once they've left
var _look := {}
# The name of whoever is to look after the whole game, as they typed it
var _typed := ""

func _init() -> void: set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func mounted() -> void:
	watch(&"asking")
	watch_screen()

func close() -> void: UiState.the.change({ &"asking": {} })

# Once what was asked is done, unless something else is asked by then
func _finish(asked: Dictionary) -> void: if is_same(UiState.the.asking, asked): close()

func _input(event: InputEvent) -> void:
	if not UiState.the.asking or not Ui.goes_back(event, self): return
	get_viewport().set_input_as_handled()
	close()

func _start(asking: Dictionary) -> void:
	if not _asking: _before = get_viewport().gui_get_focus_owner()
	_asking = asking
	_measure = asking.get("measure", "warn")
	_reason = asking.get("reason", "insults")
	_note = ""
	_hours = 24
	_is_busy = false
	_problem = ""
	_typed = ""
	var look: Variant = asking.get("look")
	_look = look if look else People.look_of(asking.get("id", asking.get("target", {}).get("player", "")))
	if not asking:
		Ui.give_back_cursor(self)
		_go_back.call_deferred()
		return
	# Such as the list of players that it was asked in, which would lie on top
	if UiPopover.opened: UiPopover.opened.close()
	Ui.lend_cursor(self)
	if Ui.device == &"touch": return
	await get_tree().process_frame
	var first := Menu.first_in(self)
	if first: first.grab_focus(Ui.device != &"pad")

# To what they were on, or to what the page behind it begins with if that's gone
func _go_back() -> void:
	if Ui.device == &"touch" or get_viewport().gui_get_focus_owner(): return
	if is_instance_valid(_before) and _before.is_visible_in_tree(): _before.grab_focus(Ui.device != &"pad")
	elif Ui.root is GameUi and Ui.root.menu.page: Ui.root.menu.focus_first()

func _pick(name: StringName, value: Variant) -> void:
	set(name, value)
	rerender()

# `about` is what to know before writing down what happened
func _why(about := "") -> Array:
	return [
		Rows.pick_row("Reason", ModerationCalls.REASON_NAMES, Moderation.REASONS, _reason, func(to: String) -> void: _pick(&"_reason", to)),
		Rows.wide_row("What happened", H.of(UiField, { &"shown": _note, &"max_length": Moderation.MAX_NOTE_LENGTH, &"placeholder_text": "Optional", &"accessibility_name": "What happened" }, null, { &"typed": func(text: String) -> void: _note = text }), about),
	]

func _take_measure() -> void:
	var asked := _asking
	_is_busy = true
	rerender()
	# The lists behind it are read again once it's gone, and have to know of it by then
	await Ui.game.take_measure(_asking.target, _asking.name, { measure = _measure, reason = _reason, note = _note, hours = _hours if Moderation.is_ban(_measure) else null }, _asking.get("look"))
	_finish(asked)

func _camp() -> String: return _asking.get("camp", UiState.the.about().get("name", "your camp"))

func _ask() -> void:
	var asked := _asking
	_is_busy = true
	_problem = ""
	rerender()
	match _asking.about:
		"report": Ui.game.report(_asking.id, _asking.name, _reason, _note)
		"block": Ui.game.block_player(_asking.id, _asking.name)
		"send-out": Ui.game.send_out(_asking.id, _asking.name, false)
		"keep-out": Ui.game.send_out(_asking.id, _asking.name, true)
		"camp-moderator": Ui.game.pick_camp_moderator(_asking.id, _asking.name)
		# The list behind it is read again once it's gone, and has to know of it by then
		"drop-camp-moderator": await Ui.game.drop_camp_moderator(_asking.id, _asking.name, _camp())
		"stop-helping": await Ui.game.stop_helping(_asking.id)
		"new-code":
			var problem: String = await Ui.game.recode_camp({ code = _asking.id, name = _asking.name })
			if problem and is_same(UiState.the.asking, asked):
				_problem = problem
				_is_busy = false
				rerender()
				return
	_finish(asked)

func _make_game_moderator() -> void:
	var asked := _asking
	_is_busy = true
	rerender()
	# The list behind it is read again once it's gone
	await Ui.game.pick_game_moderator(_asking.id, _asking.name, _typed)
	_finish(asked)

# Having someone look after the whole game, which looks like nothing else that's asked, and takes typing their name. No key does
# it: Enter does nothing in the field, and it starts at Cancel.
func _warning(asking: Dictionary) -> Array:
	var name: String = asking.name
	var can := func(what: String) -> Dictionary: return H.row([H.label("\u2022", &"OnDanger", { &"size_flags_vertical": 0 }), H.text(what, &"OnDanger")])
	return [
		# Someone else may be called the same
		H.row([
			LookPicture.of(asking.look, PICTURE),
			H.column([
				H.text(name, &"BoldLarge"),
				H.text("At " + asking.camp, &"Muted"),
				H.text(ModerationCalls.describe_since(asking.since), &"Muted") if asking.since else null,
			], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
		], 12),
		H.panel(&"DangerBox", H.column([
			H.row([H.icon(&"triangle-alert", 20, &"white"), H.text("For the whole game", &"OnDangerLarge")]),
			H.text("As a game moderator, %s can:" % name, &"OnDanger"),
			H.column([
				can.call("warn, kick and ban anyone from the whole game, at every camp"),
				can.call("read every report, and hear what was said around it"),
				can.call("go to every camp, also without being seen"),
			], 4),
			H.text("For only one camp, its owner picks a camp moderator.", &"OnDanger"),
		], 12)),
		H.column([
			H.text("Type %s to go on" % name, &"Bold"),
			H.of(UiField, { &"shown": _typed, &"max_length": Protocol.MAX_NAME_LENGTH, &"accessibility_name": "Type %s to go on" % name }, null, { &"typed": func(text: String) -> void: _pick(&"_typed", text) }),
		]),
	]

func render() -> Variant:
	var asking := UiState.the.asking
	if asking != _asking: _start(asking)
	if not asking: return null
	var name: String = asking.name
	var title := name
	var content: Array
	var action: String
	var icon: StringName
	var does := _ask
	var is_warning: bool = asking.about == "game-moderator"
	var is_good: bool = asking.about == "camp-moderator"
	var mark: Variant = null
	if asking.about == "measure":
		action = ModerationCalls.MEASURE_NAMES[_measure]
		icon = Wheels.icon_of_measure(_measure)
		does = _take_measure
		content = [
			Rows.group("", [
				Rows.pick_row("What", ModerationCalls.MEASURE_NAMES, Moderation.MEASURES, _measure, func(to: String) -> void: _pick(&"_measure", to)),
				Rows.pick_row("How long", HOURS, Moderation.BAN_HOURS, _hours, func(to: Variant) -> void: _pick(&"_hours", to), "", not Moderation.is_ban(_measure)),
			] + _why("They get to read this and the reason, but not who did it.")),
		]
	elif asking.about == "report":
		title = "Report " + name
		action = "Report"
		icon = &"flag"
		content = [
			Rows.group("", _why()),
			H.text("%s %s isn't told about it." % ["The game moderators also hear what they say now." if _reason == "voice" else "The game moderators also get what they wrote last.", name], &"Muted"),
		]
	elif is_warning:
		title = "Game moderator"
		mark = People.role_badge("moderator")
		content = _warning(asking)
	else:
		var question: Array = QUESTIONS[asking.about]
		title = question[0]
		action = question[1]
		icon = question[2]
		# The narrowest phones have no room for it next to a face
		if title == QUESTIONS["camp-moderator"][0] and not (_look and Ui.is_tiny()): mark = People.camp_badge()
		# What went wrong takes the place of the question, so that the buttons stay where they are
		content = [H.of(MarginContainer, {}, [
			H.text(question[3].format({ name = name, camp = _camp() }), &"", { &"self_modulate": Color.TRANSPARENT if _problem else Color.WHITE }),
			H.text(_problem, &"Problem", { &"size_flags_vertical": 0 }) if _problem else null,
		])]
	var edge := 8.0 if Ui.is_small() else 24.0
	return [
		H.of(ColorRect, { &"color": Color(0, 0, 0, 0.5) }, null, { &"gui_input": func(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed: close() }),
		H.keyed(asking.about, H.of(UiSheet, { &"edges": Ui.safe + Vector4(edge, edge, edge, edge), &"most": Vector2(512, 4096) }, H.panel(&"DangerMenu" if is_warning else &"Menu", H.column([
			H.row([
				LookPicture.of(_look, FACE) if _look and not is_warning else null,
				UiSnug.of(H.label(title, &"Title", { &"size_flags_horizontal": H.FILL }), mark),
				H.button("", &"IconButton", close, { &"icon": &"x", &"tooltip_text": "Close", &"least": Vector2(32, 32), &"accessibility_name": "Close" }),
			]),
			UiScroll.around(content),
			H.column([
				H.button("Cancel", &"Outline", close, { &"icon": &"x", &"size_flags_horizontal": H.FILL, &"mark": START }),
				H.button("Make game moderator", &"Danger", _make_game_moderator, { &"icon": &"shield", &"size_flags_horizontal": H.FILL, &"is_off": _is_busy or not Moderation.is_name_of(name, _typed) }),
			]) if is_warning else H.equal([
				H.button("Cancel", &"Outline", close, { &"icon": &"x", &"size_flags_horizontal": H.FILL }),
				H.button(action, &"Primary" if is_good else &"Danger", does, { &"icon": icon, &"size_flags_horizontal": H.FILL, &"is_off": _is_busy }),
			]),
		], 16)))),
	]
