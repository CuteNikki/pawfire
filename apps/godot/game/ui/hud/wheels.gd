class_name Wheels
# What there is on each of the wheels, and what picking it does

const SAY := [["wave", "Wave", &"hand"], ["yes", "Yes", &"check"], ["no", "No", &"x"], ["shrug", "Shrug", &"circle-question-mark"], ["bow", "Bow", &"theater"], ["kiss", "Blow a kiss", &"heart"]]
const FEEL := [["cheer", "Cheer", &"party-popper"], ["laugh", "Laugh", &"laugh"], ["love", "Love", &"heart-pulse"], ["shy", "Shy", &"flower-2"], ["gasp", "Gasp", &"zap"], ["cry", "Cry", &"cloud-rain"], ["grumpy", "Grumpy", &"angry"]]
const DANCE := [
	["dance", "Mix", &"shuffle"], ["dance sidestep", "Sidestep", &"footprints"], ["dance groove", "Groove", &"music"], ["dance kick", "Kicks", &"sparkles"],
	["dance arms", "Paws up", &"arrow-up-down"], ["dance disco", "Disco", &"disc-3"], ["dance hips", "Hips", &"move-horizontal"], ["dance twist", "Twist", &"tornado"],
]
const REST := [["sit", "Sit", &"armchair"], ["lie", "Lie down", &"bed-single"], ["sleep", "Sleep", &"moon-star"], ["stretch", "Stretch", &"person-standing"]]
const GROUPS := [["Say", &"hand", SAY], ["Feel", &"smile", FEEL], ["Dance", &"music", DANCE], ["Rest", &"moon", REST]]
const FOODS := { marshmallow = ["Marshmallow", &"candy"], bread = ["Stick bread", &"croissant"], sausage = ["Sausage", &"ham"], corn = ["Corn", &"wheat"], mushroom = ["Mushrooms", &"sprout"] }
const GAME_ICONS := { ticTacToe = &"tic-tac-toe", connectFour = &"grip", checkers = &"crown", chess = &"chess-knight" }
const MEASURES := [["warn", "Warn", &"triangle-alert"], ["kick", "Kick", &"door-open"], ["chat", "Chat ban", &"message-circle-off"], ["voice", "Voice ban", &"mic-off"], ["game", "Ban", &"gavel"]]
# What someone at the camp can be to the player, and what the button for asking them says then
const RELATIONS := { "friend": ["Friends", true], "asking": ["Be friends", false], "asked": ["Asked", true], "blocked": ["Add friend", true], "": ["Add friend", false] }

static func icon_of_measure(measure: String) -> StringName: return MEASURES.filter(func(one: Array) -> bool: return one[0] == measure)[0][2]

static func slice(id: String, label: String, icon: StringName, is_off := false) -> Dictionary: return { id = id, label = label, icon = icon, is_off = is_off }
static func group(label: String, icon: StringName, slices: Array, is_off := false) -> Dictionary: return { id = "group " + label, label = label, icon = icon, slices = slices, is_off = is_off }

# Nobody needs a wheel for a single slice
static func _group_of(label: String, icon: StringName, slices: Array) -> Array: return [group(label, icon, slices)] if slices.size() > 1 else slices

# --- What a cat can do on its own

# What picking an emote does instead, for someone who's sitting or lying
static func _label_now(emote: String, label: String, current: String) -> String:
	var lies := current in ["lie", "sleep"]
	if emote == "lie" and lies: return "Roll over"
	if emote == "sleep" and current == "sleep": return "Wake up"
	if emote == "sit" and lies: return "Sit up"
	if emote == "sit" and current == "sit": return "Stand up"
	return label

static func emotes() -> Array:
	var current := Ui.game.current_emote()
	return GROUPS.map(func(one: Array) -> Dictionary: return group(one[0], one[1], one[2].map(func(emote: Array) -> Dictionary: return slice(emote[0], _label_now(emote[0], emote[1], current), emote[2]))))

static func pick_emote(id: String) -> void: Ui.game.emote(id.get_slice(" ", 0), id.get_slice(" ", 1) if " " in id else "")

# In the middle, for what goes on until it's ended
static func stop() -> Dictionary:
	var current := Ui.game.current_emote()
	return { icon = &"x", label = "Stop", does = Ui.game.stop_emote } if current and Looks.is_lasting(current) else {}

# --- What there is to hold over the fire, and to play

static func foods() -> Array: return Cooking.FOODS.map(func(food: String) -> Dictionary: return slice(food, FOODS[food][0], FOODS[food][1]))
static func games() -> Array: return BoardGames.GAME_NAMES.keys().map(func(game: String) -> Dictionary: return slice(game, BoardGames.GAME_NAMES[game], GAME_ICONS[game]))

# --- What two cats can do together

# What came of asking someone into the party, or nothing
static func party_ask(player: String) -> String:
	var is_them := func(one: Dictionary) -> bool: return one.player == player
	if UiState.the.party.get("members", []).any(is_them): return "In your party"
	return "Invited" if UiState.the.party.get("waiting", []).any(is_them) else ""

static func _friend(player: String) -> Dictionary:
	for one: Dictionary in UiState.the.friends.get("friends", []): if one.player == player: return one
	return {}

# `gives` and `dances` are as of when it was opened, as the slices would move under the pointer
static func interactions(id: String, gives: bool, dances: bool) -> Array:
	var state := UiState.the
	var neighbor := state.neighbor
	var theirs: Variant = state.players.get(id, {}).get("role")
	var relation := Ui.game.relation_to(id)
	var is_blocked := relation == "blocked"
	var asked := party_ask(id)
	# Only friends know before they ask
	var takes_invites: bool = _friend(id).get("takesPartyInvites", true)
	var mine: Variant = state.my_role() if state.my_role() else null
	# What is about them as a player
	var manage := []
	if state.account:
		# They'd learn from it that the player is there
		var is_unseen: bool = state.ghost.hidden
		manage.append(slice("friend", RELATIONS[relation][0], &"user-plus", RELATIONS[relation][1] or is_unseen))
		manage.append(slice("party", asked if asked else "Invite to party" if takes_invites else "No party invites", &"headset", asked != "" or not takes_invites or is_blocked or is_unseen))
	if state.channels.near: manage.append(slice("mute", "Unmute" if state.muted.has(id) else "Mute", &"volume-2" if state.muted.has(id) else &"volume-x", is_blocked))
	if state.account:
		if is_blocked: manage.append(slice("unblock", "Unblock", &"undo-2"))
		# Those who look after the game can only be reported
		elif not theirs: manage.append(slice("block", "Block", &"ban"))
		manage.append(slice("report", "Report", &"flag"))
	# For the owner of the camp and those who help, which has nothing to do with those who look after the whole game
	var camp := []
	var rank := state.camp_rank()
	if CampTeam.may_act(rank, state.camp_rank(id)) and not theirs: camp = [slice("send-out", "Send out", &"door-open"), slice("keep-out", "Keep out", &"door-closed")]
	# Null on older servers, which have none
	var is_helping: Variant = state.players.get(id, {}).get("isCampModerator")
	if rank == CampTeam.OWNER and is_helping != null:
		camp.append(slice("drop-camp-moderator", "Remove camp moderator", &"user-minus") if is_helping else slice("camp-moderator", "Make camp moderator", &"tent-tree"))
	var moderation := []
	if Moderation.outranks(mine, theirs):
		moderation = MEASURES.map(func(one: Array) -> Dictionary: return slice("measure " + one[0], one[1], one[2]))
	var slices: Array = [
		group("Cuddle", &"hand-heart", [slice("pat", "Pat", &"hand"), slice("hug", "Hug", &"heart")], is_blocked),
		slice("whisper", "Whisper", &"message-circle", is_blocked),
	]
	slices += _group_of("Player", &"user-round", manage) + _group_of("Camp", &"tent", camp) + _group_of("Whole game", &"shield", moderation)
	if gives: slices.append(slice("give", "Offer food", &"utensils", not neighbor.get("hungry", false) or is_blocked))
	# Last, so that all others have the same number either way
	if dances: slices.append(slice("dance", "Dance along", &"music", not neighbor.get("dances", false)))
	return slices

static func write_to(id: String, name: String) -> void: UiState.the.write_to(ChatTalk.whispered(id, name))

static func pick_interaction(what: String, id: String, name: String) -> void:
	match what:
		"dance": Ui.game.dance_along()
		"give": Ui.game.offer_food()
		"pat", "hug": Ui.game.touch(what)
		"friend": Ui.game.ask_player(id, name)
		"party": Ui.game.invite_to_party(id, name)
		"mute": Ui.game.set_muted(id, name, not UiState.the.muted.has(id))
		"unblock": Ui.game.unblock_player(id, name)
		"whisper": write_to(id, name)
		"block", "report", "send-out", "keep-out", "camp-moderator", "drop-camp-moderator": UiState.the.change({ &"asking": { about = what, id = id, name = name } })
		_: UiState.the.change({ &"asking": { about = "measure", target = { player = id }, name = name, measure = what.trim_prefix("measure ") } })
