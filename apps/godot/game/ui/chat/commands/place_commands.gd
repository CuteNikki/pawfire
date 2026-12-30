class_name PlaceCommands
# Where the player is, and how they get somewhere else

static func all() -> Array[Command]: return [
	Command.new("camp", [], "Which camp this is, or goes to another one", { in_menu = true, options = [CodeOption.new({ is_optional = true })], ask = _tell_camp, run = _go_to_camp }),
	Command.new("invite", [], "Copies the link to this camp", { run = _copy_invite }),
	# These need the chat out of their way first
	Command.new("map", [], "Shows the island", { run = func(_asked: Dictionary) -> void: Ui.root.menu.open_map.call_deferred() }),
	Command.new("respawn", ["stuck"], "Takes you back to the fire", { needs_line = true, run = func(_asked: Dictionary) -> void: Ui.game.respawn() }),
	Command.new("help", ["commands", "?"], "What there is, and how it's written", { example = "party, snow", in_menu = true, is_shown = true, options = [HelpOption.new()] }),
]

static func _tell_camp(_asked: Dictionary) -> void:
	var about := UiState.the.about()
	ChatTalk.tell("This is %s, and its code is %s" % [about.name, about.code] if about.code else "This is %s, which has no code" % about.name)

static func _go_to_camp(asked: Dictionary) -> void:
	var state := UiState.the
	if asked.code == state.about().get("code"):
		ChatTalk.tell("You're at this camp already")
		return
	Ui.root.menu.join({ code = asked.code, name = "" })
	# The menu says itself what went wrong
	if state.is_in_menu(): return
	while state.is_moving: await state.changed
	# What went wrong comes right after
	await (Engine.get_main_loop() as SceneTree).process_frame
	if state.error: ChatTalk.tell(state.error, "error")

static func _copy_invite(_asked: Dictionary) -> void:
	var code: Variant = UiState.the.about().get("code")
	if not code:
		ChatTalk.tell("This camp has no code, so there's nothing to invite with", "error")
		return
	DisplayServer.clipboard_set(Ui.game.invite_to(code))
	ChatTalk.tell("Copied the link to this camp. Its code is " + code)
