class_name UiExample
extends UiGame
# A camp with a few players, friends and a party, for pictures of the interface and for trying it without a server. What's asked
# for shows in `UiState` right away, and in the console.

static func look(species: String, coat: String, more := {}) -> Dictionary:
	var made := Looks.random_look().merged({ species = species, coat = coat, hat = "none", clothes = "none" }, true)
	return made.merged(more, true)

var is_steam := false
var disconnects := "done"

static var ginger := look("cat", "ginger", { pattern = "tabby", mark = "cinnamon", eyes = "leaf", otherEye = "leaf", neck = "scarf", neckColor = "cherry" })
static var bun := look("bunny", "cream")
static var fox := look("fox", "ginger")
static var bear := look("bear", "cocoa")

static func camp(code: Variant, name: String, more := {}) -> Dictionary:
	return Camps.EVERYONES_CAMP.merged({ code = code, name = name, island = "medium", size = 12, players = 3, seed = 7 }, true).merged(more, true)

static func acquaintance(id: String, name: String, its_look: Dictionary, more := {}) -> Dictionary: return { id = id, name = name, look = its_look, player = null }.merged(more, true)

static func friend(id: String, name: String, its_look: Dictionary, more := {}) -> Dictionary:
	return acquaintance(id, name, its_look, { isOnline = true, inMenu = false, camp = null, invites = false, inParty = false, member = null, takesCampInvites = true, takesPartyInvites = true, takesWhispers = true }).merged(more, true)

static func say_line(key: int, from: String, title: String, text: String, tone := "") -> Dictionary:
	var state := UiState.the
	var who := {}
	for id: String in state.players: if state.players[id].name == from: who = { name = from, player = id, look = state.players[id].look }
	return { key = key, at = Time.get_ticks_msec(), from = who, who = {}, title = title, parts = Mentions.split(text, state.players.values()), tone = tone }

# Steam's version for a guest, or with an account that has "discord", "steam" or "both", and how far connecting the other one is
func use_steam(has: String, connecting: String) -> void:
	is_steam = true
	if has == "guest": UiState.the.change({ &"account": &"guest", &"person": {}, &"privacy": {}, &"signing_in": { state = connecting } if connecting else {} })
	UiState.the.change({ &"takes_steam": true, &"connected": { discord = has != "steam", steam = has != "discord" } if UiState.the.is_signed_in() else {} })
	# So that all of it is drawn anew
	UiState.the.change({ &"friends": UiState.the.friends.merged({ asking = [] }, true) })
	if has == "guest": return
	if has == "steam": UiState.the.change({ &"person": {} })
	if has == "both": disconnects = "" if connecting == "failed" else connecting if connecting else "done"
	elif connecting: UiState.the.change({ &"connecting": { state = connecting, to = "discord" if has == "steam" else "steam" } })

func has_steam() -> bool: return is_steam
func is_on_steam() -> bool: return is_steam
func has_screen_keyboard() -> bool: return is_steam
func steam_name() -> String: return "Biscuit" if is_steam else ""
# How that goes: "banned" with steam=both/banned, and nothing at all with steam=both/failed
func disconnect_from(_place: String) -> String: return disconnects

func fill(account: String, phase: String) -> void:
	var state := UiState.the
	var first := CampTime.calendar() - 86400000.0 * 3
	state.change({ &"catches": {
		minnow = { counts = { here = 12 }, smallest = 4, biggest = 9, first = first }, goldfish = { counts = { here = 1 }, smallest = 21, biggest = 21, first = first },
		rainBoot = { counts = { here = 3 }, smallest = 27, biggest = 31, first = first },
	} })
	state.change({ &"my_name": "Shot", &"look": ginger, &"kept": [ginger, bun, fox], &"account": StringName(account) })
	state.change({ &"camps": { camps = [camp(null, "Everyone's camp", { island = "huge", size = 100, players = 3 }), camp("BCDFGH", "Mochi's camp", { tags = ["chill", "fishing"] }), camp("GHJKMN", "A very long name of it", { accountsOnly = true, voice = false, players = 12 })], mine = camp("RRTTVV", "Shot's camp", { isPublic = false, players = 0 }) if account == "signed-in" else null } })
	if account == "signed-in":
		state.change({
			&"person": { name = "nikki", picture = null },
			&"privacy": Privacy.DEFAULT_PRIVACY.duplicate(),
			&"friends": {
				friends = [
					friend("f1", "Mochi", bun, { camp = { code = "BCDFGH", name = "Mochi's camp" }, invites = true }),
					friend("f2", "Biscuit", fox, { player = "p2", inParty = true, member = "m2", camp = { code = null, name = "Everyone's camp" } }),
					friend("f3", "Juniper with a long name", bear, { isOnline = false }),
				],
				asking = [acquaintance("a1", "Pebble", bear)], asked = [acquaintance("b1", "Clover", bun)], blocked = [acquaintance("c1", "Grumble", bear, { isGuest = false })],
				unheard = {}, muted = [],
			},
			&"party": { id = "party", you = "m1", leader = "m1", isPublic = false, comesAlong = true, waiting = [{ name = "Mochi", player = null }], members = [
				{ id = "m1", name = "Shot", look = ginger, player = "p1", isOnline = true, inMenu = false, camp = null },
				{ id = "m2", name = "Biscuit", look = fox, player = "p2", isOnline = true, inMenu = false, camp = { code = null, name = "Everyone's camp" } },
			] },
		})
	if phase != "playing": return
	var now := Time.get_ticks_msec()
	Here.move_to(&"medium", 7)
	state.change({
		&"phase": &"playing", &"you": "p1",
		&"camp": { about = camp("RRTTVV", "Shot's camp", { tags = ["chill"] }), mayChange = true, sky = CampSky.open_sky(now, CampTime.calendar()) },
		&"players": {
			p1 = { name = "Shot", look = ginger, isOwner = true, isCampModerator = false, role = "developer" if account == "signed-in" else null },
			p2 = { name = "Biscuit", look = fox, isOwner = false, isCampModerator = true, role = null },
			p3 = { name = "Mochi", look = bun, isOwner = false, isCampModerator = false, role = "moderator" },
			p4 = { name = "Juniper with a long name", look = bear, isOwner = false, isCampModerator = false, role = null },
		},
		&"pings": { p1 = 24, p2 = 61, p3 = 180, p4 = 420 },
	})
	state.change({
		&"neighbor": { id = "p2", name = "Biscuit", open = true, dances = false, hungry = true, treat = "" }, &"offer": { kind = &"cook" }, &"snowball": &"near",
		&"channels": { &"near": { is_connected = true, is_on = false, listens_only = false, unseen = false }, &"party": { is_connected = true, is_on = true, listens_only = false, unseen = false } },
	})
	state.change({ &"chat": [
		say_line(1, "Mochi", "", "Hello everyone! Who wants to go fishing?"),
		say_line(2, "Mochi", "", "The dock by the lighthouse is free"),
		say_line(3, "Biscuit", "", "Me! Wait for me @Mochi"),
		{ key = 4, at = Time.get_ticks_msec(), from = {}, who = { name = "Juniper with a long name", player = "p4", look = bear }, title = "", parts = Mentions.with_name("{name} joined", "Juniper with a long name"), tone = "joined" },
		say_line(5, "Mochi", "whispers to you", "I found a goldfish", "whisper"),
		say_line(6, "Biscuit", "to the party", "Shall we make some food later?", "party"),
		{ key = 7, at = Time.get_ticks_msec(), from = {}, who = {}, title = "", parts = [{ text = "Nobody here and no friend of yours has that name", mention = false }], tone = "error" },
	] })

# As a developer, for whom there's the most to see
func go_to_hub() -> void:
	var state := UiState.the
	var players := state.players.duplicate(true)
	for one: Dictionary in players.values(): one.merge({ isOwner = false, isCampModerator = false }, true)
	state.change({ &"camp": state.camp.merged({ about = state.camps.camps[0] }, true), &"players": players })

func join(target: Dictionary) -> void:
	print("asked: join ", target)
	UiState.the.change({ &"phase": &"joining" })
func leave() -> void:
	print("asked: leave")
	UiState.the.change({ &"phase": &"menu", &"players": {}, &"camp": {} })
func respawn() -> void: print("asked: respawn")
func quit() -> void: print("asked: quit")
func move(target: Dictionary) -> void: print("asked: move ", target)
func sign_in() -> void: print("asked: sign in")
func say(text: String) -> void:
	print("asked: say ", text)
	UiState.the.change({ &"chat": UiState.the.chat + [say_line(Time.get_ticks_usec(), "Shot", "", text)] })
func emote(name: String, move_name := "") -> void: print("asked: emote ", name, " ", move_name)
func read_own_camp() -> Variant:
	var now := CampTime.calendar()
	return { camp = camp("RRTTVV", "Shot's camp", { isPublic = false }), sky = CampSky.open_sky(now, now), now = now, hasTeam = true }
func change_own_camp(details: Dictionary, events: Array) -> bool:
	print("asked: change own camp ", details, events)
	return true
func recode_camp(own: Dictionary) -> String:
	print("asked: new code ", own)
	var state := UiState.the
	var code := { code = "WWXXZZ" }
	state.change({ &"camps": state.camps.merged({ mine = state.camps.mine.merged(code, true) }, true) })
	if state.about().get("code") == own.code: state.change({ &"camp": state.camp.merged({ about = state.about().merged(code, true) }, true) })
	return ""
func make_camp(details: Dictionary, events: Array) -> Dictionary:
	print("asked: make camp ", details, events)
	return camp("NNPPQQ", details.name)
func change_details(details: Dictionary) -> void:
	print("asked: change camp ", details)
	UiState.the.change({ &"camp": UiState.the.camp.merged({ about = UiState.the.about().merged(details, true) }, true) })
func change_sky(event: Dictionary) -> void:
	print("asked: change sky ", event)
	UiState.the.change({ &"camp": UiState.the.camp.merged({ sky = CampSky.change_sky(UiState.the.camp.sky, event, now(), CampTime.calendar()) }, true) })
func read_camp_moderators(_camp: String) -> Variant: return [{ id = "c1", name = "Biscuit", look = fox }, { id = "c2", name = "Clover", look = bun }]
func drop_camp_moderator(id: String, name: String, its_camp: String) -> void: print("asked: drop camp moderator ", id, " ", name, " of ", its_camp)
func pick_camp_moderator(_player: String, name: String) -> void: print("asked: make camp moderator ", name)
func pick_game_moderator(_player: String, name: String, typed: String) -> void: print("asked: make game moderator ", name, ", typed ", typed)
func read_camp_history(_camp: String, before: String) -> Dictionary:
	var at := CampTime.calendar()
	var me := { name = "Shot", look = ginger }
	var biscuit := { name = "Biscuit", look = fox }
	var events := [
		{ action = "edit", by = biscuit, whom = null, edits = [{ what = "name", before = "Cozy corner", after = "Shot's camp" }, { what = "tags", before = [], after = ["chill", "fishing"] }, { what = "weather", before = "clear", after = "storm" }] },
		{ action = "new-code", by = me, whom = null, edits = [] },
		{ action = "keep-out", by = biscuit, whom = { name = "Grumble", look = bear, isGuest = true }, edits = [] },
		{ action = "pick-camp-moderator", by = me, whom = { name = "Biscuit", look = fox, isGuest = false }, edits = [] },
		{ action = "edit", by = me, whom = null, edits = [{ what = "isPublic", before = false, after = true }, { what = "size", before = 6.0, after = 12.0 }, { what = "zone", before = null, after = "America/New_York" }, { what = "seasonDays", before = 7.0, after = null }] },
		{ action = "let-in", by = me, whom = { name = "Juniper with a long name", look = bear, isGuest = false }, edits = [] },
		{ action = "drop-camp-moderator", by = me, whom = { name = "Someone", look = null, isGuest = false }, edits = [] },
	]
	return _page(events, at, before)
# As many of them as `HISTORY` says in the environment, to see what a long one costs
static func _page(events: Array, at: float, before: String) -> Dictionary:
	const PAGE := 50
	var pages := maxi(OS.get_environment("HISTORY").to_int(), 1)
	var page := before.to_int() / 1000 + 1 if before else 0
	var all := []
	for i in PAGE if pages > 1 else events.size(): all.append(events[i % events.size()].merged({ id = "%d" % (page * 1000 + i), at = at - (page * PAGE + i) * 5400000.0 }))
	var is_more := page + 1 < pages
	return { events = all, more = is_more, next = "%d" % (page * 1000 + PAGE - 1) if is_more else null }
func read_staff_history(kind: String, name: String, before: String) -> Dictionary:
	if name == "nobody": return { events = [], next = null }
	var grumble := { name = "Grumble", look = bear, isGuest = true }
	var mochi := { name = "Mochi", look = bun, isGuest = false }
	var nothing := { measure = null, until = null, whom = null, reason = null, note = "", camp = null, edits = [] }
	var events := [
		{ action = "measure", by = "Mochi", measure = "chat", until = CampTime.calendar() + 86400000.0, whom = grumble, reason = "insults", note = "Shouts at everyone" },
		{ action = "pick-game-moderator", by = "Shot", whom = mochi },
		{ action = "look-into", by = "Mochi", whom = grumble, camp = "Everyone's camp" },
		{ action = "report", by = "Mochi", whom = grumble, reason = "spam", note = "", camp = "Everyone's camp" },
		{ action = "lift", by = "Shot", measure = "voice", whom = { name = "Juniper with a long name", look = bear, isGuest = false }, reason = "voice", note = "" },
		{ action = "unseen", by = "Mochi", camp = "Shot's camp" },
		{ action = "announce", by = "Shot", note = "The game restarts in 5 minutes" },
		{ action = "edit", by = "Shot", edits = [{ what = "season", before = "fall", after = "winter" }, { what = "timeCycle", before = true, after = false }] },
	].map(func(one: Dictionary) -> Dictionary: return nothing.merged(one, true))
	return _page(events if not kind else events.filter(func(one: Dictionary) -> bool: return one.measure != null) if kind == "players" else events.slice(1, 4), CampTime.calendar(), before)
func read_kept_out(_camp: String) -> Variant: return [{ id = "k1", name = "Grumble", look = bear, isGuest = true }]
func read_public_parties() -> Variant: return [{ id = "o1", name = "Mochi", look = bun, size = 3 }]
func whereabouts() -> Dictionary:
	var turn := Time.get_ticks_msec() / 4000.0
	return { you = { x = 6.0, z = 8.0, facing = turn, floor = 0.0 }, others = { p2 = { x = -20.0, z = 14.0 }, p3 = { x = 30.0 + sin(turn) * 5, z = -12.0 }, p4 = { x = 2.0, z = -40.0 } } }
func read_moderation() -> Dictionary:
	var at := CampTime.calendar() - 3600000.0
	return {
		reports = [
			{ id = "r1", name = "Grumble", look = bear, isGuest = true, by = "Mochi", at = at, camp = "Everyone's camp", lines = ["You are all bad at fishing", "Go away"], player = "p4", before = 1, reason = "insults", note = "Shouts at everyone", sound = "there" },
			{ id = "r2", name = "Thorn", look = fox, isGuest = false, by = "Biscuit", at = at, camp = "Mochi's camp", lines = [], player = null, before = 0, reason = "voice", note = "", sound = "soon" },
		],
		playing = [
			{ player = "p1", name = "Shot", look = ginger, role = "developer", isGuest = false, camp = { name = "Shot's camp" }, bars = {} },
			{ player = "p3", name = "Mochi", look = bun, role = "moderator", isGuest = false, camp = { name = "Shot's camp" }, bars = {} },
			{ player = "p9", name = "Grumble", look = bear, role = null, isGuest = true, camp = { name = "Everyone's camp" }, bars = { chat = {} } },
			{ player = "p2", name = "Biscuit", look = fox, role = null, isGuest = false, camp = { name = "Shot's camp" }, bars = {}, since = at - 4e9 },
			{ player = "p8", name = "biscuit", look = bun, role = null, isGuest = false, camp = { name = "Mochi's camp" }, bars = {}, since = at - 1e8 },
			{ player = "p4", name = "Juniper with a long name", look = bear, role = null, isGuest = false, camp = { name = "Shot's camp" }, bars = {}, since = at - 5e8 },
		],
		measures = [
			{ id = "m1", measure = "chat", name = "Grumble", look = bear, isGuest = true, by = "Shot", at = at, until = at + 86400000.0, liftedBy = null, isOn = true, reason = "insults", note = "" },
			{ id = "m2", measure = "warn", name = "Thorn", look = fox, isGuest = false, by = "Mochi", at = at, until = null, liftedBy = null, isOn = false, reason = "spam", note = "Again and again" },
		],
		moderators = [{ id = "p3", name = "Mochi", look = bun }],
	}
func take_measure(target: Dictionary, name: String, asked: Dictionary, _look: Variant = null) -> bool:
	print("asked: measure ", target, name, asked)
	return true
var _maps: IslandMaps
func picture_of_island(size: String, its_seed: int, then: Callable) -> Texture2D:
	if not _maps:
		_maps = IslandMaps.new()
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_maps)
	return _maps.picture_of(size, its_seed, then)
# How: the name of the game, and "won" after it once it's over
func sit_down(how: String) -> void:
	var is_over := how.ends_with("won")
	UiState.the.change({ &"offer": {}, &"neighbor": {}, &"board": {
		table = 0, seat = 0, game = how.trim_suffix("won"), other = "p2", turn = "" if is_over else "mine", outcome = { result = "won", how = "played" } if is_over else {}, check = false,
		wants = { mine = null, theirs = null }, until = now() + 20000 if not is_over else null, promotes = "", looks = "board",
	} })
func loudness_in_party(_id: String) -> float: return 0.6
func performance() -> Dictionary: return { fps = 60, drawing = 4.2, calls = 210, triangles = 412000, memory = 280000000, delay = 34.0 }
func set_talking(on: bool, channel := &"near") -> void:
	print("asked: talk ", channel, " ", on)
	UiState.the.change({ &"channels": UiState.the.channels.merged({ channel: UiState.the.channels[channel].merged({ is_on = on }, true) }, true) })
func set_light(on: bool) -> void: UiState.the.change({ &"light": on })
func jump() -> void: print("asked: jump")
func snowball() -> void: print("asked: snowball")
func touch(what: String) -> void: print("asked: touch ", what)
func cook(food: String) -> void: print("asked: cook ", food)
func take_offer() -> void: print("asked: take offer")
func set_muted(id: String, _name: String, on: bool) -> void: print("asked: mute ", id, " ", on)
func relation_to(id: String) -> String: return "friend" if id == "p2" else ""

# The page of the benchmark before it, or with what came out of one that was made up
static func benchmark(state := &"result") -> BenchmarkPage:
	var frames: Array[Dictionary] = []
	for i in 200: frames.append({
		at = 0.0, gap = 60.0 if i % 90 == 80 else 7.0, scripts = 2.0, drawing = 1.0, card = 0.0, parts = { &"sky": 500, &"others": 1500 }, calls = 200.0, triangles = 90000.0,
		shadow_triangles = 30000.0, interface_calls = 10.0, memory = 0.0, nodes = 900.0,
	})
	var played := FrameSums.of(frames, 7.0)
	var scenes := ["Camp by day", "Rain", "Camp by night"].map(func(name: String) -> Dictionary: return {
		name = name, loads = false, loading = 0.0, arriving = { slowest = 20.0, hitches = [], hitch_count = 0 }, played = played, flat = { all = 3.0, busy = 1.0 }, others = 0, nodes = 900, arithmetic = 1.0,
	})
	var made := Benchmark.new()
	made.state = state
	made.report = {
		at = "2026-12-27 12:00", settings = Settings.usual, page = [1280, 720], pixels = [1280, 720], sharpness = 1.0, empty = played, refresh = 7.0,
		machine = {
			program = "Chrome", is_page = true, card = "A card", api = "WebGL 2.0", threads = 8, memory = 8, processor = "", screen = [1280, 720], ratio = 1.0, touch = false, isSecure = true, build = "Build 1",
			loading = { engine = 900.0, island = 2500.0, files = 6, loaded = 30.0 },
		},
		scenes = scenes, qualities = [], costs = [], errors = [], stopped = {},
	}
	made.page.props = { &"benchmark": made }
	made.page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# It goes along with its page
	made.page.tree_exited.connect(made.free)
	return made.page
