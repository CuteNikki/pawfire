class_name PeaceCommands
# Against whoever is too loud, or worse

static func all() -> Array[Command]: return [
	Command.new("mute", [], "You don't hear their voice", { options = [PersonOption.new()], run = func(asked: Dictionary) -> void: Ui.game.set_muted(asked.to.id, asked.to.name, true) }),
	Command.new("unmute", [], "You hear them again", { options = [PersonOption.new()], run = func(asked: Dictionary) -> void: Ui.game.set_muted(asked.to.id, asked.to.name, false) }),
	Command.new("volume", [], "How loud you hear them, from %d to %d" % [VoiceLimits.LEAST, VoiceLimits.MOST], {
		options = [PersonOption.new({ goes_on = true }), NumberOption.new(&"percent", "Volume", VoiceLimits.LEAST, VoiceLimits.MOST, { step = VoiceLimits.STEP, example = "50", is_optional = true })],
		ask = _tell_volume, run = _set_volume,
	}),
	# Nobody has to be blocked twice
	Command.new("block", [], "They can't come to your camp or talk to you", { options = [PersonOption.new({ order = _unblocked_first })], run = func(asked: Dictionary) -> void: Ui.game.block_player(asked.to.id, asked.to.name) }),
	Command.new("unblock", [], "Lets them again", {
		in_menu = true, options = [PersonOption.new({ among = func(who: Dictionary) -> Array: return who.blocked, nobody = "You haven't blocked anyone with that name" })],
		run = func(asked: Dictionary) -> void: ChatTalk.about(asked.to, Ui.game.unblock, "You unblocked {name}"),
	}),
	Command.new("report", [], "Tells the game moderators about them", { options = [PersonOption.new()], run = func(asked: Dictionary) -> void: UiState.the.change({ &"asking": { about = "report", id = asked.to.id, name = asked.to.name } }) }),
]

static func _tell_volume(asked: Dictionary) -> void: Ui.game.add_about(asked.to.id, asked.to.name, "You hear {name} at %d%%" % Ui.game.volume_of(asked.to.id))

static func _set_volume(asked: Dictionary) -> void:
	Ui.game.set_volume(asked.to.id, asked.percent)
	_tell_volume(asked)

static func _unblocked_first(people: Array) -> Array:
	var is_blocked := func(one: Dictionary) -> bool: return Ui.game.relation_to(one.id) == "blocked"
	return people.filter(func(one: Dictionary) -> bool: return not is_blocked.call(one)) + people.filter(is_blocked)
