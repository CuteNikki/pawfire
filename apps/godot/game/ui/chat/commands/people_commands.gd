class_name PeopleCommands
# Whoever the player writes to, and their friends and party

const NO_FRIEND := "Nobody here and no friend of yours has that name"
const NOT_INVITED := "Nobody with that name invites you"
const NOT_IN_PARTY := "Nobody in your party has that name"
const SWITCHES := "%s invites you to their party, but you're in one already. /party join @%s switches to it"

static func all() -> Array[Command]: return [
	Command.new("whisper", ["w", "msg", "tell", "dm", "message"], "Only they can read it, and friends anywhere", {
		in_menu = true, writes = Command.WHISPER, run = ChatTalk.whisper, options = [
			PersonOption.new({
				among = func(who: Dictionary) -> Array: return who.here + who.elsewhere, away = func(who: Dictionary) -> Array: return who.friends,
				nobody = "Nobody here and no friend who is online has that name", goes_on = true,
			}),
			MessageOption.new({ is_optional = true }),
		],
	}),
	Command.new("reply", ["r"], "Answers whoever whispered to you last", {
		in_menu = true, writes = Command.WHISPER, run = ChatTalk.whisper, options = [LastOption.new(), MessageOption.new({ is_optional = true })],
	}),
	Command.new("friend", ["friends"], "Who is online, or adds and removes someone", {
		in_menu = true, example = "add @name", usual = "list",
		by_name = PersonOption.new({ among = func(who: Dictionary) -> Array: return Circle.and_around(who.asking, who.here), nobody_in_menu = Commands.AT_CAMP }),
		named = func(to: Dictionary, who: Dictionary) -> String: return "accept" if to in who.asking else "add",
		subs = [
			Command.new("add", [], "Asks someone at the camp", { at_camp = true, options = [PersonOption.new()], run = func(asked: Dictionary) -> void: Ui.game.ask_player(asked.to.id, asked.to.name) }),
			Command.new("accept", [], "Says yes to someone who asks", { options = [_asker()], run = func(asked: Dictionary) -> void: ChatTalk.about(asked.to, Ui.game.accept_friend, "You and {name} are friends now") }),
			Command.new("decline", [], "Says no, without telling them", { options = [_asker()], run = func(asked: Dictionary) -> void: ChatTalk.about(asked.to, Ui.game.drop_friend, "You said no to {name}") }),
			Command.new("remove", [], "Ends it", {
				options = [PersonOption.new({ among = func(who: Dictionary) -> Array: return who.friends, nobody = "You have no friend with that name" })],
				run = func(asked: Dictionary) -> void: ChatTalk.about(asked.to, Ui.game.drop_friend, "You removed {name}"),
			}),
			Command.new("list", [], "Who is online, and where", { tells = true, run = _show_friends }),
		],
	}),
	# Whoever is in the list first is also offered first, from what someone alone needs to what a leader does
	Command.new("party", ["p"], "Stays together, across camps", {
		in_menu = true, example = "invite @name, go", usual = "list", check = func() -> bool: return Ui.game.has_parties(),
		by_name = _friend_or_inviter(), named = _means_by_name,
		subs = [
			Command.new("create", [], "Starts one", { when = _is_alone, run = func(_asked: Dictionary) -> void: Ui.game.create_party() }),
			Command.new("invite", [], "Asks someone here, or a friend", {
				options = [PersonOption.new({ among = _around, nobody = NO_FRIEND })], run = func(asked: Dictionary) -> void: Ui.game.invite_to_party(asked.to.id, asked.to.name),
			}),
			Command.new("go", [], "Takes you to the leader's camp", { rank = Command.MEMBER, when = func(who: Dictionary) -> bool: return who.role == "member", run = func(_asked: Dictionary) -> void: Ui.game.go_to_leader() }),
			Command.new("public", [], "Anyone can join", { rank = Command.LEADER, when = func(who: Dictionary) -> bool: return _leads(who) and not who.isPublic, run = func(_asked: Dictionary) -> void: Ui.game.set_party_public(true) }),
			Command.new("private", [], "Only for those with an invite", { rank = Command.LEADER, when = func(who: Dictionary) -> bool: return _leads(who) and who.isPublic, run = func(_asked: Dictionary) -> void: Ui.game.set_party_public(false) }),
			Command.new("warp", [], "Brings everyone to your camp", { rank = Command.LEADER, at_camp = true, when = _leads, run = func(_asked: Dictionary) -> void: Ui.game.call_party() }),
			Command.new("promote", [], "Someone else leads", { rank = Command.LEADER, when = _leads, options = [_member()], run = func(asked: Dictionary) -> void: Ui.game.promote_member(asked.to.id) }),
			Command.new("kick", [], "Takes someone out", { rank = Command.LEADER, when = _leads, options = [_member()], run = func(asked: Dictionary) -> void: Ui.game.remove_member(asked.to.id) }),
			Command.new("leave", [], "You go on without them", { rank = Command.MEMBER, when = func(who: Dictionary) -> bool: return not _is_alone(who), run = func(_asked: Dictionary) -> void: Ui.game.leave_party() }),
			Command.new("disband", [], "Ends it for everyone", { rank = Command.LEADER, when = _leads, run = func(_asked: Dictionary) -> void: Ui.game.end_party() }),
			Command.new("join", ["accept"], "Goes into someone's party", {
				when = func(who: Dictionary) -> bool: return _is_alone(who) or _can_answer(who), is_first = _is_asked,
				options = [_friend_or_inviter({ usual = _only_inviter })], run = func(asked: Dictionary) -> void: Ui.game.join_party_of(asked.to.id, asked.to.name),
			}),
			Command.new("decline", [], "Says no to an invitation", { when = _can_answer, is_first = _is_asked, options = [PersonOption.new({ among = func(who: Dictionary) -> Array: return who.invites, usual = _only_inviter, nobody = NOT_INVITED })], run = func(asked: Dictionary) -> void: Ui.game.decline_party(asked.to.id) }),
			Command.new("list", [], "Who is in it, and where", { tells = true, run = _show_party }),
		],
	}),
	Command.new("partychat", ["pc"], "Only your party can read it", { in_menu = true, writes = Command.PARTY, run = ChatTalk.to_party, options = [MessageOption.new({ is_optional = true })] }),
	Command.new("players", [], "Shows who is here", { run = func(_asked: Dictionary) -> void: Ui.root.hud.show_players.call_deferred() }),
]

# --- Friends

static func _asker() -> PersonOption: return PersonOption.new({ among = func(who: Dictionary) -> Array: return who.asking, nobody = "Nobody with that name asks" })

static func _show_friends(_asked: Dictionary) -> void:
	if not Ui.game.has_account(): return
	var known := UiState.the.friends
	if not known.get("friends") and not known.get("asking"): ChatTalk.tell("No friends here yet. /friend add @name asks someone")
	for one: Dictionary in known.get("asking", []): Ui.game.add_about(one.id, one.name, "{name} wants to be friends: /friend accept " + one.name, ChatTalk.LIST)
	for one: Dictionary in known.get("friends", []): Ui.game.add_about(one.id, one.name, "{name}: " + Status.of_friend(one), ChatTalk.LIST)

# --- The party

static func _around(who: Dictionary) -> Array: return who.here + who.elsewhere
static func _leads(who: Dictionary) -> bool: return who.role == "leader"
static func _is_alone(who: Dictionary) -> bool: return who.role == ""
static func _is_asked(who: Dictionary) -> bool: return _is_alone(who) and who.invites.size() > 0
# Whoever leads a party would leave the others alone
static func _can_answer(who: Dictionary) -> bool: return not _leads(who) and who.invites.size() > 0

# Others may have a party too, that anyone can join
static func _friend_or_inviter(more := {}) -> PersonOption: return PersonOption.new({ among = func(who: Dictionary) -> Array: return Circle.and_around(who.invites, _around(who)), nobody = NO_FRIEND }.merged(more))
# There's mostly only one who invites the player
static func _only_inviter(who: Dictionary) -> Dictionary: return who.invites[0] if who.invites.size() == 1 else {}
static func _member() -> PersonOption: return PersonOption.new({ among = func(who: Dictionary) -> Array: return who.party, nobody = NOT_IN_PARTY })

# Nobody leaves the party they are in by only a name
static func _means_by_name(to: Dictionary, who: Dictionary) -> Variant:
	if not to in who.invites: return "invite"
	return { error = SWITCHES % [to.name, to.name] } if who.role else "join"

static func _show_party(_asked: Dictionary) -> void:
	var state := UiState.the
	for one: Dictionary in state.party_invites: Ui.game.add_about(one.id, one.name, "{name} invites you to their party: /party join " + one.name, ChatTalk.LIST)
	if not state.party and not state.party_invites: ChatTalk.tell(Command.NO_PARTY)
	for one: Dictionary in state.party.get("members", []):
		Ui.game.add_about(one.id, one.name, "{name}: %s%s" % ["You" if one.id == state.party.you else Status.of_member(one), ", leads the party" if one.id == state.party.leader else ""], ChatTalk.LIST)
