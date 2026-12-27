class_name UiExample
extends UiGame
# A camp with a few players, friends and a party, for pictures of the interface and for trying it without a server. What's asked
# for shows in `UiState` right away, and in the console.

static func look(species: String, coat: String, more := {}) -> Dictionary:
	var made := Looks.random_look().merged({ species = species, coat = coat, hat = "none", clothes = "none" }, true)
	return made.merged(more, true)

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
	return { key = key, from = who, who = {}, title = title, parts = Mentions.split(text, state.players.values()), tone = tone }

func fill(account: String, phase: String) -> void:
	var state := UiState.the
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
	state.change({
		&"phase": &"playing", &"you": "p1",
		&"camp": { about = camp("RRTTVV", "Shot's camp", { tags = ["chill"] }), mayChange = true, sky = CampSky.open_sky(now, CampTime.calendar()) },
		&"players": {
			p1 = { name = "Shot", look = ginger, isOwner = true, role = "developer" if account == "signed-in" else null },
			p2 = { name = "Biscuit", look = fox, isOwner = false, role = null },
			p3 = { name = "Mochi", look = bun, isOwner = false, role = "moderator" },
			p4 = { name = "Juniper with a long name", look = bear, isOwner = false, role = null },
		},
		&"pings": { p1 = 24, p2 = 61, p3 = 180, p4 = 420 },
	})
	state.change({ &"chat": [
		say_line(1, "Mochi", "", "Hello everyone! Who wants to go fishing?"),
		say_line(2, "Mochi", "", "The dock by the lighthouse is free"),
		say_line(3, "Biscuit", "", "Me! Wait for me @Mochi"),
		{ key = 4, from = {}, who = { name = "Juniper with a long name", player = "p4", look = bear }, title = "", parts = Mentions.with_name("{name} joined", "Juniper with a long name"), tone = "joined" },
		say_line(5, "Mochi", "whispers to you", "I found a goldfish", "whisper"),
		say_line(6, "Biscuit", "to the party", "Shall we make some food later?", "party"),
		{ key = 7, from = {}, who = {}, title = "", parts = [{ text = "Nobody here and no friend of yours has that name", mention = false }], tone = "error" },
	] })

func join(target: Dictionary) -> void:
	print("asked: join ", target)
	UiState.the.change({ &"phase": &"joining" })
func leave() -> void:
	print("asked: leave")
	UiState.the.change({ &"phase": &"menu", &"players": {}, &"camp": {} })
func respawn() -> void: print("asked: respawn")
func move(target: Dictionary) -> void: print("asked: move ", target)
func sign_in() -> void: print("asked: sign in")
func say(text: String) -> void:
	print("asked: say ", text)
	UiState.the.change({ &"chat": UiState.the.chat + [say_line(Time.get_ticks_usec(), "Shot", "", text)] })
func emote(name: String, move_name := "") -> void: print("asked: emote ", name, " ", move_name)
func read_own_camp() -> Variant:
	var now := CampTime.calendar()
	return { camp = camp("RRTTVV", "Shot's camp", { isPublic = false }), sky = CampSky.open_sky(now, now), now = now }
