class_name Protocol
# packages/shared/src/protocol.ts: what the game and the server tell each other. All messages are JSON, other than `moves`,
# which MovePackets reads. Their names and what's in them are the same as in Pawfire, in camelCase, also in the dictionaries
# the game keeps. All numbers from the server are floats. `?` marks what may be missing.
#
# A pose is { x, y, z, yaw, speed, grounded, flies? }, see Pose. A dance is { seed, since }: its number decides which moves
# follow each other, so everyone with the same one dances in sync.
#
# A player is
#   id
#   number: a short one instead of the id, for what is sent all the time. It's someone else's once they have left.
#   name, look, pose
#   isOwner: whether the camp is theirs
#   isCampModerator: whether its owner has picked them to help with it. Older servers don't say.
#   role: whether they look after the whole game, one of Moderation.ROLES or null
#   emote: one that goes on until they move, for those who join in the middle of it, or null
#   dance: which one it is while they dance, or null
#   floatie, light, snowball: whether they have one
#   afk: whether they said that they are away for a while. Older servers don't say.
#   fishing: { x, z }, where their bobber floats while they fish, or null
#   carries: what hangs on their rod, see Fish, or null
#   snack: what they have on a stick, see Cooking, or null
#
# What the game sends. Session has a method for each, so that nobody else needs to know:
#   join { name, look, camp: its code or null for everyone's, browser, at?: a pose, from before losing the connection,
#       hidden?: to come without anyone seeing, was?: the id they had before }
#   menu { name, look, browser }: they are in the menu that the game opens with, for their friends and their party to know
#   move { pose }
#   emote { emote: null to stop, seed?, to?: whom they open their arms for }
#   touch { touch, to, seed? }: a hug only happens if `to` has their arms open for this player
#   look { look }, floatie { on }, light { on }, afk { on }, details { details: see Camps }
#   time { hour?, moves?, zone? }, weather { change }, season { change: a season, "stop" or "go" }, rule { rule, value }
#   cast { at: { x, z } }, reel, release { at }
#   cook { food: one of Cooking.FOODS, or "catch" for what hangs on their rod }, kindle, take, eat, offer { to }, accept { from }
#   snowball, throw { from, velocity: { x, y, z } }, splat { to }
#   sit-down { table, seat, game }, get-up, play { move, at: how many moves there were before }, give-up, next-game { game }
#   ping, respawn
#   roll { of: "dice" or "coin" }
#   chat { text, to?, action?: whether it's what they do, never with `to` }, party-chat { text }, friend-chat { to: the friendship's id, text }
#   ghost { hidden?, flying? }, go-to { to }, bring { who }, look-into { report }, announce { text }
#
# What the server sends:
#   pong
#   welcome { time, you, players, about: see Camps, mayChange, campTime, campWeather, campSeason, lit: which of the smaller
#       fires burn, tables: see TableRules }
#   about { about }: with a `table` for each of its tables after that if it's another island, joined { player, isBack: whether they only lost the connection }, left { id }, pings { pings: { id: ms } }
#   moves { time, moves: [[number, Pose]] }: those who are far away aren't in every one of them
#   emote { id, emote, dance, to?, seed? }: dances also go to the dancer, who learns when theirs began, and hugs to both
#   look { id, look }, floatie { id, on }, light { id, on }, afk { id, on }
#   time { id: null if the clock was only put right, campTime, set: whether to another time, rather than stopping or going on }
#   weather { id, campWeather, campTime, change }
#   season { id: null if it began by itself, campSeason, change }
#   camp { campTime, campWeather, campSeason }: as it was before the server started again
#   rule { id, campTime, campWeather, campSeason, rule, value }
#   fishing { id, at: null if a line is gone }: one's own only comes back if it wasn't allowed
#   bite { id }, catch { id, catch: null for nothing }, release { id, at }
#   snack { id, snack: null once it's gone, how: "cook", "take", "eat", "give" or "get", other? }: also one's own
#   fire { fire, lit }, table { table, state }, played { table, move, until }
#   snowball { id, on }: one's own only comes back if they couldn't, throw { id, from, velocity }, splat { id, to }
#   offer { id, to }: only the two of them hear about it
#   roll { id, name, of, side: from 1 on, where the first one of a coin is heads }: also one's own
#   chat { id, name, text, to?, action? }: with `to` it's a whisper, which also goes back to the one who sent it
#   whisper-closed { to }, whisper-gone { to }, friend-chat { friend, name: always the friend's, text, sent }
#   friend-missed { friend, why: "away" or "closed" }
#   friends { news }, party { party, invites, news, run }, party-chat { id, name, text }: without an id the game says it, in the menu
#   party-voice { party, member, url, token, listensOnly, unseen }, voice { url, token, listensOnly, unseen }
#   follow { name, look, camp: { code, name } }: the leader of their party went there
#   go { camp: { code, name } }: they have opened the link of that camp in their browser. Only for the program.
#   correct { pose, by?, look? }: go back here, or `by` put them there
#   role { id, role, mayChange?, isNew? }, ghost { hidden, flying }, bars { bars }
#   camp-moderator { id: null if they aren't here, on, camp?: what it's called, only for who it is about }: someone helps with the camp
#   game-moderator { on, name, look, by }: the same for the whole game, for everyone else who looks after that
#   measure { measure, until, lifted, reason, note }, reports { open, news: { name, by, look } }, announcement { text, failed }

const MAX_NAME_LENGTH := 20
const MAX_CHAT_LENGTH := 160
# How many messages and rolls someone can send at once, and how long it takes to earn them back, in ms
const CHATS := { most = 5, window = 5000 }
# How often positions are sent, both ways, per second
const SEND_RATE := 15
# How many different dances there are
const SEEDS := 4294967296
# The moves a dance is made of. A dance whose number is that of a move, from 0 on, has no others.
const DANCE_MOVES: Array[String] = ["sidestep", "groove", "kick", "arms", "disco", "hips", "twist"]
# How far someone can be for a pat or a hug, in metres, as those who touch walk up to them first
const TOUCH_REACH := 1.6

# Why the server closed the connection: the camp has no room left, there's none with that code, its owner has blocked them, it's
# only for players with an account, they were banned from the game, they were sent away,
const CLOSE_FULL := 4001
const CLOSE_GONE := 4002
const CLOSE_BLOCKED := 4003
const CLOSE_GUEST := 4004
const CLOSE_BANNED := 4005
const CLOSE_KICKED := 4006
# they have to come back right away, as someone new to the others: with another pass for the voice chat, or their account plays
# somewhere else now
const CLOSE_AGAIN := 4007
const CLOSE_ELSEWHERE := 4008

# How many random bytes the id is made of that a guest's device gives itself
const BROWSER_BYTES := 16
# What tells the server who a guest is, for what isn't sent through the game's connection
const BROWSER_HEADER := "Pawfire-Browser"

const CLIENT_EVENTS: Array[String] = ["join", "menu", "move", "emote", "touch", "look", "floatie", "light", "afk", "details", "time", "weather", "season", "rule", "cast", "reel", "release", "cook", "kindle", "take", "eat", "offer", "accept", "snowball", "throw", "splat", "sit-down", "get-up", "ping", "awake", "play", "give-up", "next-game", "respawn", "roll", "chat", "party-chat", "friend-chat", "ghost", "go-to", "bring", "look-into", "announce"]
const SERVER_EVENTS: Array[String] = ["pong", "welcome", "about", "joined", "left", "pings", "moves", "emote", "look", "floatie", "light", "afk", "time", "weather", "season", "camp", "rule", "fishing", "bite", "catch", "release", "snack", "fire", "table", "played", "snowball", "throw", "splat", "offer", "roll", "chat", "whisper-closed", "whisper-gone", "friend-chat", "friend-missed", "friends", "party", "party-chat", "party-voice", "follow", "go", "voice", "correct", "role", "ghost", "bars", "measure", "reports", "announcement"]

static var browser_pattern := RegEx.create_from_string("^[\\da-f]{%d}$" % (BROWSER_BYTES * 2))

static func is_browser(value: Variant) -> bool: return value is String and browser_pattern.search(value) != null

static func new_browser() -> String: return Crypto.new().generate_random_bytes(BROWSER_BYTES).hex_encode()

# What the server sent, or an empty one if it can't be read
static func read(packet: PackedByteArray, is_text: bool) -> Dictionary:
	if not is_text: return MovePackets.read_moves(packet) if packet.size() >= MovePackets.HEAD else {}
	var event: Variant = JSON.parse_string(packet.get_string_from_utf8())
	return event if event is Dictionary and event.get("type") is String else {}
