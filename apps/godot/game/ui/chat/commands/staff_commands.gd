class_name StaffCommands
# Only for those who look after the whole game. Nobody else gets to know that they are there.

static func all() -> Array[Command]: return [
	Command.new("fly", [], "Starts or stops flying", { rank = Command.MODERATOR, needs_line = true, run = func(_asked: Dictionary) -> void: Ui.game.set_flying(not UiState.the.ghost.flying) }),
	Command.new("vanish", [], "Nobody sees you, or everyone again", { rank = Command.MODERATOR, needs_line = true, run = func(_asked: Dictionary) -> void: Ui.game.set_hidden(not UiState.the.ghost.hidden) }),
	Command.new("goto", ["tp"], "Takes you to them", { rank = Command.MODERATOR, needs_line = true, options = [PersonOption.new()], run = func(asked: Dictionary) -> void: Ui.game.go_to(asked.to.id) }),
	Command.new("bring", [], "Brings them to you", { rank = Command.MODERATOR, needs_line = true, options = [PersonOption.new()], run = func(asked: Dictionary) -> void: Ui.game.bring(asked.to.id) }),
	Command.new("moderate", [], "Warns, kicks or bans them from the whole game", {
		rank = Command.MODERATOR, options = [PersonOption.new()], run = func(asked: Dictionary) -> void: UiState.the.change({ &"asking": { about = "measure", target = { player = asked.to.id }, measure = "warn", name = asked.to.name } }),
	}),
	Command.new("announce", [], "Everyone who plays reads it", { is_public = true, rank = Command.DEVELOPER, needs_line = true, options = [MessageOption.new()], run = func(asked: Dictionary) -> void: Ui.game.announce(asked.text) }),
]
