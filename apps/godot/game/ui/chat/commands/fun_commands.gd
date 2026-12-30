class_name FunCommands
# What characters do, for the fun of it

# Every emote but dancing, and what it does
const EMOTES := {
	wave = "Says hello", bow = "Very polite", yes = "Nods", no = "Shakes your head", shrug = "Who knows", kiss = "Blows a kiss",
	cheer = "Hooray", laugh = "That was funny", love = "Your heart beats faster", shy = "Hides a little", gasp = "What a surprise", cry = "So sad", grumpy = "Not amused",
	sit = "Takes a seat, or gets up", lie = "Lies down, or rolls over", sleep = "Good night, or good morning",
	stretch = "Long and slow",
}
const DANCES := {
	sidestep = "From side to side", groove = "Nice and easy", kick = "Legs up", arms = "Paws up", disco = "Points at the stars", hips = "Swings them", twist = "Round and round",
}
# What they are called on the wheel
const ON_THE_WHEEL := { kicks = "kick", paws = "arms" }
# Every food there is to cook, and what it's like
const FOODS := { marshmallow = "Sweet, and gone in no time", bread = "Dough around a stick", sausage = "Hearty", corn = "Straight from the cob", mushroom = "From the forest" }

static func all() -> Array[Command]: return [
	Command.new("emote", [], "Also without it, such as /wave", { example = "wave, laugh, dance disco", is_optional = true, subs = _emotes() }),
	Command.new("pat", [], "For someone close by", { needs_line = true, options = [_close_by()], run = _touch }),
	Command.new("hug", [], "Opens your arms for them, or hugs them back", { needs_line = true, options = [_close_by()], run = _touch }),
	Command.new("light", ["lantern", "torch", "lamp"], "Takes out your lantern or torch, or puts it away", { run = func(_asked: Dictionary) -> void: Ui.game.set_light(not UiState.the.light) }),
	Command.new("floatie", [], "Puts one on, or takes it off", { run = func(_asked: Dictionary) -> void: Ui.game.toggle_floatie() }),
	Command.new("me", [], "Tells everyone here what you do", { is_public = true, is_paced = true, needs_line = true, options = [MessageOption.new({ example = "looks at the stars", hint = "What you do" })], run = _act }),
	Command.new("afk", ["away"], "Shows that you're away, until you move", { run = func(_asked: Dictionary) -> void: Ui.game.set_away(not UiState.the.players.get(UiState.the.you, {}).get("afk", false)) }),
	Command.new("roll", ["dice"], "Rolls a die, for everyone to see", { is_public = true, is_paced = true, needs_line = true, run = _roll.bind("dice") }),
	Command.new("flip", ["coin"], "Flips a coin, for everyone to see", { is_public = true, is_paced = true, needs_line = true, run = _roll.bind("coin") }),
	Command.new("snowball", [], "Makes one, or throws it", { needs_line = true, run = func(_asked: Dictionary) -> void: Ui.game.snowball() }),
	Command.new("cook", [], "At a fire that burns", { example = "marshmallow, corn", needs_line = true, options = [WordOption.new(&"food", FOODS)], run = func(asked: Dictionary) -> void: Ui.game.cook(asked.food) }),
	# This needs the chat out of its way first
	Command.new("photo", [], "Hides everything for a picture", { run = func(_asked: Dictionary) -> void: UiState.the.change.call_deferred({ &"is_photo": true }) }),
]

static func _emotes() -> Array:
	var emotes := EMOTES.keys().map(func(emote: String) -> Command: return Command.new(emote, [], EMOTES[emote], { is_alone = true, run = func(_asked: Dictionary) -> void: Ui.game.emote(emote) }))
	# With those that are over quickly before it, and those that go on after it
	emotes.insert(EMOTES.keys().find("sit"), Command.new("dance", [], "A mix, or one move such as /dance disco", {
		options = [WordOption.new(&"move", DANCES, { also = ON_THE_WHEEL, takes_first = true, is_optional = true, left_out = "" })], run = func(asked: Dictionary) -> void: Ui.game.emote("dance", asked.move),
	}))
	return emotes

static func _close_by() -> PersonOption: return PersonOption.new({ goes_on = true, order = _nearest_first })

static func _nearest_first(people: Array) -> Array:
	var there := Ui.game.whereabouts()
	if not there: return people
	var far := {}
	for one: Dictionary in people: far[one.id] = Exact.hypot(there.others[one.id].x - there.you.x, there.others[one.id].z - there.you.z) if there.others.has(one.id) else INF
	var sorted := people.duplicate()
	sorted.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return far[one.id] < far[other.id])
	return sorted

# A pat or a hug, as the command is called
static func _touch(asked: Dictionary) -> void:
	if Ui.game.relation_to(asked.to.id) == "blocked": Ui.game.add_about(asked.to.id, asked.to.name, ChatTalk.BLOCKED, "error")
	else: Ui.game.touch_someone(asked.command.name, asked.to.id)

static func _act(asked: Dictionary) -> void:
	if Ui.game.is_barred("chat"): return
	if UiState.the.ghost.hidden: ChatTalk.tell(ChatTalk.UNSEEN, "error")
	else: Ui.game.say_action(Texts.clean_text(asked.text, Protocol.MAX_CHAT_LENGTH))

static func _roll(_asked: Dictionary, of: String) -> void:
	if UiState.the.ghost.hidden: ChatTalk.tell(ChatTalk.UNSEEN, "error")
	else: Ui.game.roll(of)
