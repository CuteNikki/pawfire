class_name Command
# Something to type into the chat after a slash, or a word that can come after one, such as the "invite" of /party. All that the game
# knows about it is in its entry: see Commands for where those are, and docs/development.md for how to add one.

# What the player is at the camp or in their party for what it changes, or what they are in the whole game. Those for the whole game
# and what an owner alone does aren't there for anyone else. Whatever tells something without changing it is for everyone.
const MEMBER := &"member"
const LEADER := &"leader"
const TEAM := &"team"
const OWNER := &"owner"
const MODERATOR := &"moderator"
const DEVELOPER := &"developer"

const NO_PARTY := "You aren't in a party. /party create starts one"
const ONLY_LEADER := "Only the leader of the party can do that"
const ONLY_OWNERS := "Only owners can, at camps of their own"
const ONLY_OWNER := "Only the camp's owner can change that"
const ONLY_TEAM := "Only the camp's owner and its camp moderators can change that"

# Whom a message is for that comes after it, see `writes`
const WHISPER := &"whisper"
const PARTY := &"party"

var name: String
# Other names that it has. The first of them is the one worth knowing.
var also: Array
var about: String
# What can come after it, to see how it's written. Only if its options don't say that themselves.
var example := ""
# What has to come after it, one CommandOption after another
var options := []
# What it can do, if that's more than one thing, as commands of their own
var subs := []
# The one of those that's meant when there's nothing after it
var usual := ""
# Whom it's about if there's a name in place of one of them, and which of them that means: that gets whom, and the circle, and
# returns its name, or { error }
var by_name: PersonOption
var named := Callable()
# Whether those are commands of their own as well, such as /wave
var is_optional := false
# The least that it takes, one of those above
var rank := &""
# Whether it works in the menu too, as it isn't about a camp. Its subs do as well, but for those that say `at_camp`.
var in_menu := false
var at_camp := false
# Does it, with the values of its options by their names. Those with `writes` return what stays in the field, see ChatTalk.send.
var run := Callable()
# What it tells instead if its last option is left out. That's about the camp, so in the menu it needs that option.
var ask := Callable()
# Whether it can be done at all right now, which tells why if it can't
var check := Callable()
# Whether the chat stays open after it, as there's something to read
var tells := false
# Whether all there is to it is what's suggested while it's typed, so it's never sent
var is_shown := false
# Whether it does nothing without a connection. All others work anyway, are told once it's back, or say themselves if they failed.
var needs_line := false
# Whether it's a mistake if there's something after it
var is_alone := false
# Whether it's worth to be suggested right now, and before all others. Gets the circle.
var when := Callable()
var is_first := Callable()
# Whom what's typed after it is written to: WHISPER or PARTY, or nothing if it's no message
var writes := &""

# Whether everyone reads what comes of it as something the player says
var is_public := false
# Whether the server counts it among the messages at the camp, and leaves out what's too many of them, see ChatPace
var is_paced := false

# Where it belongs in the help, the id of one of Commands.groups
var group := &""
# How it's written, with the command that it's a part of
var path := ""

func _init(its_name: String, others: Array, what: String, more := {}) -> void:
	name = its_name
	also = others
	about = what
	for key: String in more:
		assert(key in self, "/%s has no '%s'" % [name, key])
		set(key, more[key])
	for option: CommandOption in options.slice(0, -1): assert(not option is PersonOption or option.goes_on, "/%s has something after a name, which needs goes_on" % name)
	path = "/" + name
	if not example: example = " ".join(PackedStringArray(options.map(func(option: CommandOption) -> String: return option.example).filter(func(text: String) -> bool: return text != "")))
	for sub: Command in subs:
		if not is_optional: sub.path = path + " " + sub.name
		sub.in_menu = in_menu and not sub.at_camp
		if not sub.check.is_valid(): sub.check = check

func is_called(typed: String) -> bool: return typed == name or typed in also

# The part of it with that name, or null
func sub(typed: String) -> Command:
	var at := subs.find_custom(func(one: Command) -> bool: return one.is_called(typed))
	return subs[at] if at >= 0 else null

# Whether nothing has to come after it
func is_whole() -> bool: return not options and not subs

func begins_with_name() -> bool: return options and options[0] is PersonOption

# How to write it
func usage() -> String: return "%s %s" % [path, example] if example else path

func wrong_usage() -> String: return "Write it like this: " + usage()

# Whether the player can use it, if they are at the right place for that. Whoever isn't allowed to can't see it either, unless it tells
# something for everyone.
func is_for(who: Dictionary) -> bool:
	match rank:
		MODERATOR: return who.staff in [MODERATOR, DEVELOPER]
		DEVELOPER: return who.staff == DEVELOPER
		OWNER: return who.owns or ask.is_valid()
	return true

# What everyone reads doesn't work while someone is picked, see ChatTalk.send
func is_offered(who: Dictionary) -> bool: return is_for(who) and (in_menu or not who.inMenu) and not (is_public and who.isPrivate) and (not when.is_valid() or when.call(who))

# Why the player can't change that, or ""
func refusal() -> String:
	var state := UiState.the
	match rank:
		MEMBER, LEADER: return NO_PARTY if not state.party else ONLY_LEADER if rank == LEADER and state.party.leader != state.party.you else ""
		TEAM, OWNER:
			if state.camp.get("mayChange", false) or state.camp_rank() == CampTeam.OWNER or rank == TEAM and state.camp_rank(): return ""
			return ONLY_OWNERS if not state.about().get("code") else ONLY_TEAM if rank == TEAM else ONLY_OWNER
	return ""
