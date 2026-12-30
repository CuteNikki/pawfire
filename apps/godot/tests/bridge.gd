extends "res://tests/checks.gd"
# Whether the interface shows what the session knows, and what it asks for gets to the session or the world. Without a server: the
# connection only listens, and so does the world.

class Listener extends Connection:
	var said := []
	func _init() -> void: pass
	func open() -> void: pass
	func step() -> void: pass
	func is_open() -> bool: return true
	func send(event: Dictionary) -> void: said.append(event.duplicate(true))
	func ping() -> void: said.append({ type = "ping" })

# Everything the player is asked for ends up in the same list
class FakePart extends RefCounted:
	var asked: Array
	func _init(its_asked: Array) -> void: asked = its_asked

class FakeSnow extends FakePart:
	func make_or_throw() -> void: asked.append(["make_or_throw"])

class FakeOffers extends FakePart:
	func take() -> void: asked.append(["take"])
	func toggle_floatie() -> void: asked.append(["toggle_floatie"])

class FakeErrands extends FakePart:
	func touch(what: StringName) -> void: asked.append(["touch", what])
	func touch_someone(what: StringName, id: String) -> void: asked.append(["touch_someone", what, id])
	func accept_food() -> void: asked.append(["accept_food"])

class FakeNeighbors extends FakePart:
	var keeps := false
	func dance_along() -> void: asked.append(["dance_along"])
	func offer_food() -> void: asked.append(["offer_food"])

class FakeFire extends FakePart:
	func cook(food: String) -> void: asked.append(["cook", food])

class FakeWay extends FakePart:
	func play_game(game: String) -> void: asked.append(["play_game", game])

class FakeFlight extends FakePart:
	func fly(on: bool) -> void: asked.append(["fly", on])

class FakePlayer extends RefCounted:
	var asked := []
	var snow := FakeSnow.new(asked)
	var offers := FakeOffers.new(asked)
	var errands := FakeErrands.new(asked)
	var neighbors := FakeNeighbors.new(asked)
	var at_fire := FakeFire.new(asked)
	var way_to_table := FakeWay.new(asked)
	var flight := FakeFlight.new(asked)
	func emote(name: StringName, move := "") -> void: asked.append(["emote", name, move])
	func stop_emote() -> void: asked.append(["stop_emote"])
	func emote_now() -> StringName: return &"sit"
	func set_away(on: bool) -> void: asked.append(["set_away", on])

class FakeControls extends RefCounted:
	var asked := []
	func jump() -> void: asked.append(["jump"])

class FakeTable extends RefCounted:
	var asked := []
	func next() -> void: asked.append(["next"])
	func promote(into: String) -> void: asked.append(["promote", into])

class FakeWorld extends RefCounted:
	var player := FakePlayer.new()
	var controls := FakeControls.new()
	var table := FakeTable.new()
	var asked := []
	func respawn() -> void: asked.append(["respawn"])
	func set_menu_open(on: bool) -> void: asked.append(["set_menu_open", on])
	func set_posing(on: bool) -> void: asked.append(["set_posing", on])
	func try_floatie(on: bool) -> void: asked.append(["try_floatie", on])
	func try_light(on: bool) -> void: asked.append(["try_light", on])
	func set_light(on: bool) -> void: asked.append(["set_light", on])
	func set_menu_size(left: float, bottom: float, top: float) -> void: asked.append(["set_menu_size", left, bottom, top])
	func picture_of(_look: Dictionary, _then: Callable) -> Texture2D: return null
	func picture_of_find(_find: String, _is_known: bool, _then: Callable) -> Texture2D: return null
	func picture_of_island(_size: String, _its_seed: int, _then: Callable) -> Texture2D: return null
	func whereabouts() -> Dictionary: return { others = {} }
	func set_talking(on: bool, channel: StringName) -> void: asked.append(["set_talking", on, channel])
	func microphones() -> Array: return [{ id = "a", name = "A" }]
	func try_microphone(on: bool) -> bool:
		asked.append(["try_microphone", on])
		return on
	func microphone_level() -> float: return 0.5
	func open_benchmark() -> void: asked.append(["open_benchmark"])
	func performance() -> Dictionary: return { fps = 60 }

# The base class does these well enough for the game, too
const SAME_AS_BASE: Array[String] = ["can_vibrate"]

var session: Session
var bridge: SessionBridge
var world := FakeWorld.new()
var line := Listener.new()
var game: PawfireGame
var news: Array[StringName] = []

func run() -> void:
	# Nothing here may change the player's own settings
	var settings := Settings.the.values.duplicate()
	var file: Variant = FileAccess.get_file_as_string(Settings.FILE) if FileAccess.file_exists(Settings.FILE) else null
	session = Session.new(Storage.new("user://test-bridge"), "http://127.0.0.1:1")
	root.add_child(session)
	session.connection = line
	session.my_name = "Ada"
	bridge = SessionBridge.new(session)
	game = PawfireGame.new(session, world)
	is_complete()
	at_the_start()
	own_camp_goes()
	UiState.the.changed.connect(func(name: StringName) -> void: news.append(name))
	await at_a_camp()
	both_ways()
	asks_the_session()
	await asks_the_world()
	Settings.the.values = settings
	if file == null: DirAccess.remove_absolute(Settings.FILE)
	else: FileAccess.open(Settings.FILE, FileAccess.WRITE).store_string(file)
	session.free()

# Everything the interface can ask for is answered, and everything in the session that it knows too is copied
func is_complete() -> void:
	var own := {}
	for method: Dictionary in (PawfireGame as GDScript).get_script_method_list(): own[method.name] = own.get(method.name, 0) + 1
	for method: Dictionary in (UiGame as GDScript).get_script_method_list():
		if method.name in SAME_AS_BASE: continue
		# Those from the class it extends are in the list as well
		is_true(own.get(method.name, 0) > 1, "PawfireGame has its own '%s'" % method.name)
	var copied: Array = SessionBridge.SAME + SessionBridge.NAMES + SessionBridge.OFTEN + [&"camp"]
	var known := (Session as GDScript).get_script_property_list().map(func(property: Dictionary) -> String: return property.name)
	for property: Dictionary in UiState.the.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name in known: is_true(StringName(property.name) in copied, "the bridge copies '%s'" % property.name)
	for name: StringName in copied: is_true(name in session and name in UiState.the, "'%s' is in both" % name)

# With whoever signs out
func own_camp_goes() -> void:
	session.update({ account = "signed-in" })
	UiState.the.change({ &"camps": { camps = [{ code = null, name = "Everyone's camp" }], mine = { code = "BCDFGH", name = "Quiet corner" } } })
	session.update({ account = "guest" })
	is_equal([UiState.the.camps.mine, UiState.the.camps.camps.size()], [null, 1], "a guest has no camp")
	session.update({ account = "" })
	UiState.the.change({ &"camps": {} })

func at_the_start() -> void:
	var state := UiState.the
	is_equal([state.my_name, state.look, state.kept, state.phase, state.players, state.camp], ["Ada", session.look, session.kept, "menu", {}, {}], "there from the start")
	is_true(typeof(state.phase) == TYPE_STRING_NAME and typeof(state.account) == TYPE_STRING_NAME, "with the names the interface compares")

func player(id: String, number: float, called: String) -> Dictionary:
	return { id = id, number = number, name = called, look = session.look, pose = Pose.at(Vector3.ZERO, 0).to_message(), isOwner = id == "me", role = "developer" if id == "me" else null, emote = null, dance = null, floatie = false, light = false, fishing = null, carries = null, snack = null, snowball = false }

func at_a_camp() -> void:
	var state := UiState.the
	var now := CampTime.calendar()
	var sky := CampSky.open_sky(now, now)
	var about := Camps.EVERYONES_CAMP.merged({ code = "BCDFGH", name = "Cozy corner" }, true)
	session.updates.be_welcomed({ you = "me", time = now, players = [player("me", 0, "Ada"), player("b", 1, "Bee")], lit = [], tables = [], about = about, mayChange = true, campTime = sky.time, campWeather = sky.weather, campSeason = sky.season }, ServerClock.here())
	is_equal([state.phase, state.you, state.about().name, state.my_role()], ["playing", "me", "Cozy corner", "developer"], "at a camp")
	is_equal(state.players.b, { name = "Bee", look = session.look, isOwner = false, isCampModerator = null, role = null, afk = null }, "who else is there, right away")
	is_equal([state.camp.mayChange, state.camp.sky.time, state.camp.sky.weather, state.camp.sky.season], [true, sky.time, sky.weather, sky.season], "what it's like there")
	news.clear()
	session.updates.apply({ type = "fishing", id = "b", at = { x = 1, z = 2 } })
	await process_frame
	is_equal(news, [], "what doesn't show there isn't news")
	session.updates.apply({ type = "look", id = "b", look = Looks.random_look() })
	for text: String in ["one", "two"]: session.chat.add_line("", text)
	is_equal(news, [], "what comes in bursts waits for the end of the frame")
	await process_frame
	news.sort()
	is_equal([news, state.chat.size(), state.players.b.look], [["chat", "players"], session.chat.lines.size(), session.players.b.look], "and comes once")
	is_equal([state.camp_rank(), state.camp_rank("b"), state.camp_address()], ["owner", "", CampTeamCalls.OWN], "whose camp it is")
	session.updates.apply({ type = "camp-moderator", id = "b", on = true })
	await process_frame
	is_equal([state.camp_rank("b"), session.camp_rank("b"), state.players.b.role], ["camp-moderator", "camp-moderator", null], "helps with the camp, and with nothing else")
	session.updates.apply({ type = "left", id = "b" })
	await process_frame
	is_equal(state.players.keys(), ["me"], "gone")

func both_ways() -> void:
	var state := UiState.the
	state.write_to({ id = "b", name = "Bee" })
	is_equal([session.whisper_to.name, session.to_party, session.chat_opened], ["Bee", false, 1], "whom the interface writes to")
	session.write_to_party()
	is_equal([state.whisper_to, state.to_party, state.chat_opened], [{}, true, 2], "and the session")
	# Only the player decides that everyone reads what they write, as the session forgets some on the way to another camp
	for whom: Dictionary in [{ whisper_to = { id = "b", name = "Bee" }, to_party = false }, { whisper_to = {}, to_party = true }]:
		session.update(whom)
		session.update({ whisper_to = {}, to_party = false })
		is_equal([[state.whisper_to, state.to_party], [session.whisper_to, session.to_party]], [whom.values(), whom.values()], "whoever was picked stays that")
	state.change({ &"to_party": false })
	is_equal([session.whisper_to, session.to_party], [{}, false], "until the player picks everyone")
	session.update({ error = "Oh no" })
	is_equal(state.error, "Oh no", "what went wrong")
	state.change({ &"error": "", &"asking": { about = "block", id = "b", name = "Bee" } })
	is_equal([session.error, session.asking.about], ["", "block"], "was read")
	session.change_weather("aurora")
	is_equal([Settings.of(&"weather"), Settings.of(&"time"), Settings.of(&"aurora")], ["camp", "camp", "camp"], "sees what everyone does")
	Settings.change({ &"weather": &"fog" })
	session.change_weather("rain")
	is_true(typeof(Settings.of(&"weather")) == TYPE_STRING_NAME and Settings.of(&"weather") == &"camp", "instead of their own weather")

func asks_the_session() -> void:
	line.said.clear()
	game.say("hello")
	game.whisper("psst", "b")
	game.change_sky({ type = "season", change = "winter" })
	game.change_details(UiState.the.about())
	game.set_hidden(true)
	game.go_to("b")
	game.bring("b")
	game.announce("Hi all")
	game.give_up()
	game.get_up()
	is_equal(line.said.map(func(event: Dictionary) -> String: return event.type), ["chat", "chat", "season", "details", "ghost", "go-to", "bring", "announce", "give-up", "get-up"], "what the server hears")
	is_equal([line.said[1].to, line.said[3].details.has("code")], ["b", false], "about whom")
	game.change_name("Adah")
	game.set_hat("frog")
	game.keep_look()
	is_equal([UiState.the.my_name, UiState.the.look.hat, UiState.the.kept.size()], ["Adah", "frog", session.kept.size()], "who they are")
	game.drop_look(session.look)
	is_true(not Saves.has_look(UiState.the.kept, session.look), "not kept anymore")
	game.set_target({ code = "BCDFGH", name = "Cozy corner" })
	is_equal([UiState.the.target.code, game.invite_to("BCDFGH")], ["BCDFGH", "http://127.0.0.1:1/join?camp=BCDFGH"], "where to")
	game.add_about("b", "Bee", "{name} is nice")
	bridge.flush()
	is_equal(UiState.the.chat[-1].parts[0], { text = "Bee", mention = true }, "a line about someone")
	is_equal([game.has_parties(), game.relation_to("b"), game.is_barred("chat")], [false, "", false], "what they are told")
	game.set_volume("b", 60)
	is_equal([game.volume_of("b"), UiState.the.volumes], [60, { b = 60 }], "how loud someone is")
	is_equal([game.performance().fps, line.said[-1].type], [60, "ping"], "how it runs")
	var count := line.said.size()
	is_equal([game.performance().has("delay"), line.said.size()], [true, count], "without asking each time how long the server takes")

func asks_the_world() -> void:
	for one: RefCounted in [world, world.player, world.controls, world.table]: one.asked.clear()
	game.emote("dance", "floss")
	game.stop_emote()
	game.snowball()
	game.take_offer()
	game.touch("hug")
	game.touch_someone("pat", "b")
	game.toggle_floatie()
	game.set_away(true)
	game.dance_along()
	game.cook("corn")
	game.offer_food()
	game.accept_food()
	game.play_game("chess")
	game.set_flying(true)
	game.set_flying(false)
	is_equal(world.player.asked, [["emote", "dance", "floss"], ["stop_emote"], ["make_or_throw"], ["take"], ["touch", "hug"], ["touch_someone", "pat", "b"], ["toggle_floatie"], ["set_away", true], ["dance_along"], ["cook", "corn"], ["offer_food"], ["accept_food"], ["play_game", "chess"], ["fly", true], ["fly", false]], "what the player does")
	game.keep_neighbor(true)
	is_equal([world.player.neighbors.keeps, game.current_emote()], [true, "sit"], "and is")
	is_true(typeof(game.current_emote()) == TYPE_STRING, "as the interface wants it")
	game.jump()
	game.next_at_table()
	game.promote_pawn("queen")
	is_equal([world.controls.asked, world.table.asked], [[["jump"]], [["next"], ["promote", "queen"]]], "with keys, and at a table")
	game.respawn()
	game.set_menu_open(true)
	game.set_posing(true)
	game.try_floatie(true)
	game.try_light(true)
	game.set_light(false)
	game.set_menu_size(1, 2, 3)
	game.set_talking(true)
	is_true(await game.try_microphone(true), "there is a microphone")
	game.open_benchmark()
	is_equal(world.asked, [["respawn"], ["set_menu_open", true], ["set_posing", true], ["try_floatie", true], ["try_light", true], ["set_light", false], ["set_menu_size", 1, 2, 3], ["set_talking", true, "near"], ["try_microphone", true], ["open_benchmark"]], "everything else")
	var nothing := func() -> void: pass
	is_equal([game.picture_of({}, nothing), game.picture_of_find("perch", true, nothing), game.picture_of_island("small", 7, nothing), game.whereabouts(), game.microphones().size(), game.microphone_level()], [null, null, null, { others = {} }, 1, 0.5], "what the world knows")
