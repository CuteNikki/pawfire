extends "res://tests/checks.gd"
# What the player's Discord app is told, with one made up that listens on a socket of its own

const PATIENCE := 3.0
const CODE := "BCDFGH"

# What a Discord does with what it gets: it says hello, answers everything, and remembers what it should show
class Fake:
	var server := UDSServer.new()
	var path := ""
	var other: StreamPeerUDS
	var came: PackedByteArray = []
	var app := ""
	var shown: Array = []
	var pings := 0
	var pongs := 0
	var answers := true

	func _init(its_path: String) -> void:
		path = its_path
		DirAccess.remove_absolute(path)
		server.listen(path)

	func say(kind: int, about: Dictionary, parts := 1) -> void:
		var words := JSON.stringify(about).to_utf8_buffer()
		var bytes := PackedByteArray()
		bytes.resize(8)
		bytes.encode_u32(0, kind)
		bytes.encode_u32(4, words.size())
		bytes.append_array(words)
		var size := ceili(bytes.size() / float(parts))
		for i in parts: other.put_data(bytes.slice(i * size, (i + 1) * size))

	func step() -> void:
		if server.is_connection_available():
			other = server.take_connection()
			came.clear()
		if is_alone(): return
		if other.get_available_bytes(): came.append_array(other.get_data(other.get_available_bytes())[1])
		while came.size() >= 8 and came.size() >= 8 + came.decode_u32(4):
			var length := came.decode_u32(4)
			hear(came.decode_u32(0), JSON.parse_string(came.slice(8, 8 + length).get_string_from_utf8()))
			came = came.slice(8 + length)

	func hear(kind: int, about: Dictionary) -> void:
		match kind:
			DiscordLine.HELLO:
				app = about.client_id
				if answers: say(DiscordLine.FRAME, { cmd = "DISPATCH", evt = "READY", data = { v = 1, user = { username = "Ä" } } }, 3)
			DiscordLine.FRAME:
				shown.append(about.args.get("activity"))
				say(DiscordLine.FRAME, { cmd = about.cmd, nonce = about.nonce, evt = null, data = {} })
			DiscordLine.PING:
				pings += 1
				say(DiscordLine.PONG, about)
			DiscordLine.PONG: pongs += 1

	func is_alone() -> bool:
		if other: other.poll()
		return other == null or other.get_status() != StreamPeerSocket.STATUS_CONNECTED

	func stop() -> void:
		if other: other.disconnect_from_host()
		other = null
		server.stop()

var session: Session
var status: DiscordStatus
var fake: Fake
var now := 100_000

func run() -> void:
	is_equal(DiscordStatus.is_possible(), false, "not while someone tries something")
	var folder := OS.get_temp_dir().path_join("pawfire-discord-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(folder)
	session = Session.new(Storage.new("user://test-discord"), ServerAddress.LIVE)
	status = DiscordStatus.new(session)
	session.look = session.look.merged({ species = "redPanda" }, true)
	what_it_says()
	what_they_do()
	var path := folder.path_join("discord")
	status.line.only = path
	await play(0.1)
	is_equal(status.line.is_open(), false, "no Discord, and nothing happens")
	fake = Fake.new(path)
	await talk()
	await lose_it(path)
	await stay_quiet()
	fake.stop()
	finds_it(folder)
	status.free()
	session.free()
	Settings.change(Settings.page_of(&"privacy", Settings.usual), false)
	remove(folder)

func remove(folder: String) -> void:
	for inside in DirAccess.get_directories_at(folder): remove(folder.path_join(inside))
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

func at(about: Dictionary, others := 0, is_mine := false) -> void:
	var players := { me = { isOwner = is_mine } }
	for i in others: players[str(i)] = { isOwner = false }
	session.update({ phase = "playing", you = "me", camp = { about = Camps.EVERYONES_CAMP.merged(about, true) } })
	session.players = players

func what_it_says() -> void:
	var only_the_game := ["timestamps", "assets"]
	var said := status.activity()
	is_equal(said.keys(), only_the_game, "only the game in the menu")
	is_equal([said.assets.small_text, said.assets.small_image], ["Red panda", DiscordStatus.PICTURES % "redPanda"], "and which animal")
	at({}, 2)
	said = status.activity()
	is_equal([said.details, said.party.size, said.buttons], ["Everyone's camp", [3, 100], [{ label = "Join the camp", url = "https://play.pawfire.xyz/join" }]], "everyone's camp")
	var hub: String = said.party.id
	at({ code = CODE, name = "Foxes", isPublic = true, size = 4 }, 2)
	said = status.activity()
	is_equal([said.details, said.party.size, said.buttons[0].url], ["Foxes", [3, 4], "https://play.pawfire.xyz/join?camp=" + CODE], "an open camp")
	is_true(said.party.id != hub and said.party.id == status.activity().party.id, "each camp has a party of its own")
	at({ code = CODE, name = "Foxes", isPublic = true, size = 4 }, 3)
	is_equal(status.activity().has("buttons"), false, "no button where there's no room")
	at({ code = CODE, name = "F", isPublic = true, size = 4 })
	is_equal(status.activity().details, "Camp F", "a name that's too short for Discord")
	for is_mine: bool in [false, true]:
		at({ code = CODE, name = "Secret", isPublic = false, size = 4 }, 1, is_mine)
		said = status.activity()
		is_equal([said.details, said.party.size, said.has("buttons")], [CampStatus.INVITE_ONLY, [2, 4], false], "an invite-only camp stays secret, mine: %s" % is_mine)
		is_true(not JSON.stringify(said).contains(CODE) and not JSON.stringify(said).contains("Secret"), "neither its name nor its code are anywhere")
	Settings.change({ &"discord_own": true }, false)
	said = status.activity()
	is_equal([said.details, said.buttons[0].url], ["Secret", "https://play.pawfire.xyz/join?camp=" + CODE], "unless its owner wants others to come")
	at({ code = CODE, name = "Secret", isPublic = false, size = 4 }, 1)
	is_equal(status.activity().details, CampStatus.INVITE_ONLY, "but never someone else's")
	Settings.change({ &"discord_own": false }, false)
	at({}, 2)
	Settings.change({ &"discord_join": false }, false)
	is_equal([status.activity().has("details"), status.activity().has("buttons")], [true, false], "without a button")
	Settings.change({ &"discord_join": true, &"discord_camp": false }, false)
	is_equal(status.activity().keys(), only_the_game, "without the camp")
	Settings.change({ &"discord_animal": false }, false)
	is_equal(status.activity().assets.keys(), ["large_image"], "without the animal")
	Settings.change({ &"discord_camp": true, &"discord_animal": true }, false)
	for seen: String in ["online", "nothing"]:
		session.privacy = Privacy.DEFAULT_PRIVACY.merged({ seen = seen }, true)
		is_equal(status.activity().keys(), only_the_game, "friends can't see where they are: " + seen)
	session.privacy = Privacy.DEFAULT_PRIVACY
	is_equal(status.activity().has("details"), true, "friends can see where they are")
	session.privacy = {}
	session.account = "signed-in"
	is_equal(status.activity().keys(), only_the_game, "the server hasn't said yet whether friends can")
	session.account = "guest"
	is_equal(status.activity().has("details"), true, "guests have nothing to choose")
	session.ghost = { hidden = true, flying = false }
	is_equal(status.activity().keys(), only_the_game, "someone who looks after the game, unseen")
	session.ghost = { hidden = false, flying = false }
	session.phase = "menu"
	is_equal(status.activity().keys(), only_the_game, "back in the menu")

# At every place there is, and next to it
func what_they_do() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var land := Here.land
	is_equal(DiscordWords.PLACES.keys().filter(func(kind: StringName) -> bool: return not kind in Spot.KINDS and not kind in Hangout.KINDS), [], "only places there are")
	is_equal((Spot.KINDS + Hangout.KINDS.keys()).filter(func(kind: StringName) -> bool: return not kind in DiscordWords.PLACES), [], "and all of them")
	var stands := func(x: float, z: float) -> Vector3: return Vector3(x, land.floor_height(x, z), z)
	is_equal(DiscordWords.words(land, stands.call(3, 3), {}), "Around the campfire", "by the fire")
	for one: Point in land.hangouts + land.spots:
		var kind: StringName = one.kind
		if kind == &"spring": continue
		is_equal(DiscordWords.words(land, stands.call(one.x, one.z), {}), DiscordWords.PLACES[kind], "right there: " + kind)
		is_equal(DiscordWords.words(land, stands.call(one.x + 3, one.z), {}), DiscordWords.PLACES[kind], "next to it: " + kind)
	for spring in land.springs:
		is_equal(DiscordWords.words(land, Vector3(spring.x, spring.water - 0.3, spring.z), {}), "In the hot spring", "in the water")
		is_equal(DiscordWords.words(land, stands.call(spring.x + 5, spring.z), {}), "By the hot spring", "next to it")
	for deck in land.decks:
		var middle := deck.beside(deck.rotation, deck.length / 2)
		if deck.kind == &"dock": is_equal(DiscordWords.words(land, stands.call(middle.x, middle.z), {}), "On the dock", "on it")
	is_equal(DiscordWords.words(land, Vector3(land.half + 10, -0.55, 0), {}), "Swimming", "out at sea")
	is_equal(DiscordWords.words(land, Vector3(land.half + 10, 9, 0), {}), DiscordWords.ELSEWHERE, "above it")
	is_equal(DiscordWords.words(land, stands.call(3, 3), { fishing = { x = 1, z = 1 }, snack = null }), "Fishing", "what they do says more")
	is_equal(DiscordWords.words(land, stands.call(3, 3), { fishing = null, snack = { food = "marshmallow" } }), "Cooking over the fire", "something on their stick")
	is_equal(DiscordWords.words(land, stands.call(3, 3), {}, "connectFour"), "Playing connect four", "a game")

# Lets the time go by quickly for the status, and as it is for the sockets
func play(seconds: float) -> void:
	for i in ceili(seconds * 10):
		now += 100
		status.step(now)
		if fake: fake.step()
		await process_frame

func until(is_so: Callable, what: String) -> void:
	var tries := 0
	while not is_so.call() and tries < 600:
		tries += 1
		await play(0.1)
	is_true(is_so.call(), what)

func talk() -> void:
	await until(func() -> bool: return fake.shown.size() == 1, "Discord came later, and is found")
	is_equal(fake.app, DiscordStatus.APP, "as Pawfire")
	is_equal(fake.shown[0].has("details"), false, "the menu")
	at({}, 2)
	await until(func() -> bool: return fake.shown.size() == 2, "the camp")
	is_equal([fake.shown[1].details, fake.shown[1].party.size], ["Everyone's camp", [3, 100]], "with everyone who's there")
	await play(3)
	for i in 40:
		at({}, i % 7)
		await play(0.5)
	is_true(fake.shown.size() <= 2 + 5, "20 seconds with many who come and go: %d changes" % (fake.shown.size() - 2))
	await play(5)
	var size := fake.shown.size()
	is_equal(fake.shown[-1].party.size[0], session.players.size(), "the last one is right")
	await play(40)
	is_equal([fake.shown.size(), fake.pings >= 2], [size, true], "nothing changes, so it's only asked whether it's still there")
	var lighthouse: Spot = Here.land.spots.filter(func(one: Spot) -> bool: return one.kind == &"lighthouse")[0]
	is_equal(fake.shown[-1].state, CampStatus.AT_CAMP, "nobody knows yet where they are")
	session.last_pose = Pose.at(Vector3(lighthouse.x + 2, 1, lighthouse.z)).to_message()
	await until(func() -> bool: return fake.shown[-1].state == "By the lighthouse", "right away after they came")
	size = fake.shown.size()
	session.last_pose = Pose.at(Vector3(3, 1, 3)).to_message()
	await play(3)
	session.last_pose = Pose.at(Vector3(lighthouse.x + 2, 1, lighthouse.z)).to_message()
	await play(10)
	is_equal(fake.shown.size(), size, "only for a moment somewhere else")
	session.last_pose = Pose.at(Vector3(3, 1, 3)).to_message()
	await until(func() -> bool: return fake.shown[-1].state == "Around the campfire", "gone there for longer")
	Settings.change({ &"discord_doing": false }, false)
	await until(func() -> bool: return fake.shown[-1].state == CampStatus.AT_CAMP, "turned off")
	Settings.change({ &"discord_doing": true }, false)
	session.last_pose = {}
	fake.say(DiscordLine.PING, { a = 1 })
	await until(func() -> bool: return fake.pongs == 1, "the other way around as well")

func lose_it(path: String) -> void:
	fake.stop()
	await play(1)
	is_equal(status.line.is_open(), false, "Discord was closed")
	fake = Fake.new(path)
	await until(func() -> bool: return fake.shown.size() == 1, "and opened again")
	is_equal(fake.shown[0].details, "Everyone's camp", "it knows all of it")
	fake.stop()
	fake = Fake.new(path)
	fake.answers = false
	await until(func() -> bool: return fake.app != "", "one that doesn't answer")
	await play(6)
	is_equal([status.line.is_open(), fake.shown.size()], [false, 0], "isn't waited for")
	fake.answers = true
	await until(func() -> bool: return fake.shown.size() == 1, "until it does")

func stay_quiet() -> void:
	Settings.change({ &"discord": false }, false)
	await play(0.5)
	is_equal([status.line.is_open(), fake.is_alone()], [false, true], "turned off, so Discord forgets all of it")
	var size := fake.shown.size()
	await play(40)
	is_equal(fake.shown.size(), size, "and hears nothing anymore")
	Settings.change({ &"discord": true }, false)
	await until(func() -> bool: return fake.shown.size() > size, "turned on again")

# The usual places, in a folder that only has what this test puts there
func finds_it(folder: String) -> void:
	var before := OS.get_environment("XDG_RUNTIME_DIR")
	OS.set_environment("XDG_RUNTIME_DIR", folder)
	var line := DiscordLine.new()
	is_equal(line.open(), false, "none there")
	for place: String in ["discord-ipc-3", "app/com.discordapp.Discord/discord-ipc-0", "snap.discord/discord-ipc-0"]:
		var path := folder.path_join(place)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		# One that crashed is in the way
		var dead := UDSServer.new()
		dead.listen(folder.path_join("discord-ipc-0"))
		var server := UDSServer.new()
		server.listen(path)
		dead = null
		is_equal([line.open(), server.is_connection_available()], [true, true], "found at " + place)
		line.close()
		server.stop()
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(folder.path_join("discord-ipc-0"))
	OS.set_environment("XDG_RUNTIME_DIR", before)
