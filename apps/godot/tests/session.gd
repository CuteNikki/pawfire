extends "res://tests/checks.gd"
# Two players in one program on a real server, started by tools/compare/run-session.ts, which says where to stand for what

const Typist := preload("res://tests/typist.gd")
const PATIENCE := 15.0

var ada: Session
var bee: Session
var spots: Dictionary
# What each has heard and which sounds they wanted
var heard := { ada = [], bee = [] }
var sounds := { ada = [], bee = [] }

const ADAS_WALK := 9
const ADAS_LOW := 2

# A lost connection is waited for by the server, for 20 seconds
const LEAVES_WITHIN := 5.0

func run() -> void:
	for argument in OS.get_cmdline_user_args(): if argument.begins_with("--spots="): spots = JSON.parse_string(argument.trim_prefix("--spots="))
	ada = new_player("ada")
	bee = new_player("bee")
	await until(func() -> bool: return ada.phase == "playing" and bee.phase == "playing" and ada.players.size() == 2 and bee.players.size() == 2, "both are at the camp")
	is_equal(ada.account, "", "a server without accounts")
	is_equal([ada.players.size(), bee.players.size()], [2, 2], "they see each other")
	is_equal([ada.motions.keys(), bee.motions.keys()], [[bee.you], [ada.you]], "where the other one is")
	is_equal(ada.players[bee.you].look, bee.look, "what the other one looks like")
	is_equal([ada.camp.about.code, ada.camp.mayChange, ada.tables.size()], [null, true, 4], "everyone's camp")
	await talk()
	await do_things()
	await change_the_sky()
	await move_and_dance()
	await play_a_game()
	await cook()
	await throw_snowballs()
	await fish()
	await hold_arms_open()
	await lose_the_server()
	bee.leave()
	is_equal([bee.phase, bee.players.size(), bee.camp], ["menu", 0, {}], "back in the menu")
	await until(func() -> bool: return ada.players.size() == 1 and ada.motions.is_empty(), "the other one is gone")
	is_true(&"left" not in sounds.ada, "nobody hears who leaves the hub")
	ada.free()
	bee.free()

func new_player(called: String) -> Session:
	var folder := "user://test-session/" + called
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray(): DirAccess.remove_absolute(folder.path_join(file))
	var session := Session.new(Storage.new(folder))
	session.heard.connect(func(event: Dictionary, _arrived: float) -> void: heard[called].append(event))
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds[called].append(sound))
	root.add_child(session)
	session.update({ my_name = called.capitalize() })
	session.start()
	session.join()
	is_equal(session.phase, "joining", "on the way")
	return session

func until(is_so: Callable, what: String, patience := PATIENCE) -> void:
	var began := Time.get_ticks_msec()
	while not is_so.call() and Time.get_ticks_msec() - began < patience * 1000: await process_frame
	is_true(is_so.call(), what)

func seconds(time: float) -> void: await create_timer(time).timeout

# What the last line of the chat says
func last_line(session: Session, back := 1) -> String:
	if session.chat.lines.size() < back: return ""
	return "".join(session.chat.lines[-back].parts.map(func(part: Dictionary) -> String: return part.text))

func type(session: Session, text: String) -> Dictionary: return Typist.send(session, text)

# Loses the connection and comes back somewhere else, which is how anyone gets far quickly without walking
func go(session: Session, spot: Dictionary, yaw := 0.0) -> void:
	var before := session.you
	session.pose_now = func() -> Pose: return Pose.at(Vector3(spot.x, spot.y, spot.z), yaw)
	session.connection.line.close()
	await until(func() -> bool: return session.phase == "reconnecting", "lost the connection")
	await until(func() -> bool: return session.phase == "playing" and session.you != before, "and is back")
	is_true(Pose.from(session.myself().pose).place().distance_to(Vector3(spot.x, spot.y, spot.z)) < 0.01, "at the same place")
	is_equal(last_line(session), "Back online", "and says so")

func talk() -> void:
	is_equal(type(ada, "Hi @bee, how are you?").text, "", "sent")
	await until(func() -> bool: return bee.chat.lines.size() == 1 and ada.chat.lines.size() == 1, "everyone reads it")
	is_equal(bee.chat.lines[-1].parts, [{ text = "Hi ", mention = false }, { text = "@Bee", mention = true }, { text = ", how are you?", mention = false }], "with a name in it")
	is_equal([bee.chat.lines[-1].from.name, bee.chat.lines[-1].from.player], ["Ada", ada.you], "from her")
	type(bee, "/w ada psst")
	await until(func() -> bool: return ada.last_whisper == bee.you, "whispers")
	is_equal([ada.chat.lines[-1].title, bee.chat.lines[-1].title, bee.whisper_to.name], ["whispers to you", "whispers to Ada", "Ada"], "to her")
	is_equal([sounds.ada, sounds.bee], [[&"sent", &"whisper"], [&"message", &"sent"]], "what that sounds like")
	bee.update({ whisper_to = {} })
	var dots := func(session: String) -> Array: return heard[session].filter(func(event: Dictionary) -> bool: return event.type == "typing").map(func(event: Dictionary) -> Array: return [event.id, event.on])
	ada.write(true)
	await until(func() -> bool: return dots.call("bee") == [[ada.you, true]], "sees that she writes")
	ada.say("Done")
	await until(func() -> bool: return dots.call("bee").size() == 2 and last_line(bee) == "Done", "until it's sent")
	ada.write(false)
	ada.write(true, bee.you)
	await until(func() -> bool: return dots.call("bee").size() == 3, "also a whisper")
	ada.write(false)
	await until(func() -> bool: return dots.call("bee") == [[ada.you, true], [ada.you, false], [ada.you, true], [ada.you, false]], "or nothing after all")
	is_equal(dots.call("ada"), [], "and doesn't hear about herself")
	type(ada, "/wisper Bee secret")
	is_equal(last_line(ada), "There is no /wisper. Did you mean /whisper?", "never sends a wrong command")
	type(ada, "/pc hello")
	is_equal(last_line(ada), "You aren't in a party. /party create starts one", "no party")
	type(ada, "/party create")
	is_equal(last_line(ada), "There are no parties on this server", "and none here")
	type(ada, "/friend")
	is_equal(last_line(ada), "There are no accounts on this server", "nor friends")
	ada.measure_delay()
	await until(func() -> bool: return ada.delay() >= 0, "how long an answer takes")
	is_true(ada.delay() < 500, "which isn't long")

func do_things() -> void:
	ada.say_action("waves at @bee")
	await until(func() -> bool: return bee.chat.lines[-1].tone == "action", "sees what she does")
	is_equal([last_line(bee), last_line(ada)], ["Ada waves at @Bee", "Ada waves at @Bee"], "with her name in it")
	for of: String in ["dice", "coin"]:
		ada.roll(of)
		await until(func() -> bool: return bee.chat.lines[-1].tone == of and ada.chat.lines[-1].tone == of, "everyone sees the " + of)
		is_equal(last_line(ada), last_line(bee), "and the same side of it")
	is_true(last_line(bee) in ["Ada flipped a coin: heads", "Ada flipped a coin: tails"], "which is one of two")
	ada.set_afk(true)
	await until(func() -> bool: return bee.players[ada.you].get("afk", false), "sees that she's away")
	ada.set_afk(false)
	await until(func() -> bool: return not bee.players[ada.you].afk, "and back")

func change_the_sky() -> void:
	var wanted := []
	ada.settings_wanted.connect(func(change: Dictionary) -> void: wanted.append(change))
	type(ada, "/weather rain")
	await until(func() -> bool: return bee.camp.weather.picked == "rain", "it rains for everyone")
	is_equal([bee.weather(), last_line(bee), wanted], ["rain", "Ada made it rain", [{ weather = "camp" }]], "and says so")
	type(bee, "/weather")
	is_equal(last_line(bee), "It's raining, and stays that way", "the answer")
	type(ada, "/time 18:30")
	await until(func() -> bool: return last_line(bee) == "Ada set the time to 18:30", "another time")
	is_near(bee.hour(), 18.5, "the hour", 0.05)
	type(ada, "/gamerules dayMinutes 40")
	await until(func() -> bool: return last_line(bee) == "Ada made a day take 40 min", "a rule")
	is_equal(bee.rules().dayMinutes, 40, "is what was set")
	type(ada, "/season winter")
	await until(func() -> bool: return bee.season() == "winter", "winter")
	is_equal(last_line(bee), "Ada turned it into winter", "who did that")
	is_near(ada.now(), bee.now(), "both clocks", 30)
	type(ada, "/seed")
	is_equal(last_line(ada), "The seed of this island is 153, and its size is huge", "the seed")
	type(ada, "/seed 5")
	is_equal(last_line(ada), "Only owners can, at camps of their own", "which nobody changes here")

func move_and_dance() -> void:
	var from := Pose.from(ada.myself().pose)
	var turned := 0.0
	var began := Time.get_ticks_msec()
	# Around on the spot, and a little back and forth, for a second and a half
	while Time.get_ticks_msec() - began < 1500:
		turned = (Time.get_ticks_msec() - began) / 500.0
		var walks := Pose.at(Vector3(from.x + sin(turned) * 0.2, from.y, from.z), turned, 0.4)
		walks.gait = ADAS_WALK
		walks.low = ADAS_LOW
		ada.tell_pose(walks)
		await process_frame
	ada.tell_pose(Pose.at(from.place(), turned), true)
	await until(func() -> bool: return bee.motions[ada.you].poses[-1].speed == 0, "the last step arrives")
	is_true(bee.motions[ada.you].poses.any(func(pose: Pose) -> bool: return pose.gait == ADAS_WALK), "and in which way she walked")
	is_true(bee.motions[ada.you].poses.any(func(pose: Pose) -> bool: return pose.low == ADAS_LOW), "and that she was on all fours")
	is_equal(bee.motions[ada.you].poses[-1].low, 0, "until she stood up")
	var sleeps := Pose.at(from.place(), turned)
	sleeps.dozes = true
	ada.tell_pose(sleeps, true)
	await until(func() -> bool: return bee.motions[ada.you].poses[-1].dozes, "someone else sees her doze")
	ada.tell_pose(Pose.at(from.place(), turned), true)
	await until(func() -> bool: return not bee.motions[ada.you].poses[-1].dozes, "and that she woke up")
	await seconds(0.5)
	var motion: RemoteMotion = bee.motions[ada.you]
	var shown := motion.at(bee.clock.playback_time())
	is_true(shown.place().distance_to(from.place()) < 0.02 and absf(RemoteMotion.turn(shown.yaw, turned)) < 0.01, "and is where she is: %s, %s" % [shown.place(), from.place()])
	var moves: int = heard.bee.filter(func(event: Dictionary) -> bool: return event.type == "moves").size()
	is_true(moves > 15 and moves < 30, "heard %d times where she was" % moves)
	ada.emote("dance", 3)
	await until(func() -> bool: return bee.players[ada.you].emote == "dance", "dances")
	await until(func() -> bool: return ada.myself().dance != null and ada.myself().dance.since == bee.players[ada.you].dance.since, "since the same moment")
	bee.set_floatie(true)
	bee.set_light(true)
	await until(func() -> bool: return ada.players[bee.you].floatie and ada.players[bee.you].light, "a floatie and a light")
	bee.wardrobe.set_hat("frog")
	await until(func() -> bool: return ada.players[bee.you].look.hat == "frog", "another hat")
	is_equal(bee.storage.read_guest().look.hat, "frog", "which is saved")
	ada.stop_emote()
	await until(func() -> bool: return bee.players[ada.you].emote == null, "stops")

func play_a_game() -> void:
	var at := int(spots.table)
	await go(ada, spots.seats[0])
	await go(bee, spots.seats[1])
	is_true(bee.light and bee.myself().floatie, "still has the light and the floatie")
	await until(func() -> bool: return ada.players.has(bee.you) and ada.players[bee.you].floatie, "for the others, too")
	ada.sit_down(at, 0, "ticTacToe")
	await until(func() -> bool: return bee.tables[at].state.seats[0] == ada.you, "sits down")
	is_equal(ada.play_of().turn, "", "waits for someone")
	bee.sit_down(at, 1, "ticTacToe")
	await until(func() -> bool: return ada.tables[at].match != null and bee.tables[at].match != null, "the game begins")
	var first := ada if ada.play_of().turn == "mine" else bee
	var second := bee if first == ada else ada
	is_equal([first.play_of().turn, second.play_of().turn, first.play_of().other], ["mine", "theirs", second.you], "someone begins")
	var cells := [0, 3, 1, 4, 2]
	for i in cells.size():
		var player := first if i % 2 == 0 else second
		await until(func() -> bool: return player.play_of().turn == "mine", "it's their turn")
		player.play({ from = null, to = cells[i] })
		await until(func() -> bool: return first.tables[at].match.moves.size() == i + 1 and second.tables[at].match.moves.size() == i + 1, "both see the move")
	await until(func() -> bool: return first.play_of().outcome and second.play_of().outcome, "it's over")
	is_equal([first.play_of().outcome, second.play_of().outcome], [{ result = "won", how = "played" }, { result = "lost", how = "played" }], "who has won")
	is_equal(first.tables[at].match.rules.marked(first.tables[at].match.position), [0, 1, 2], "with what")
	first.want_game("chess")
	second.want_game("chess")
	await until(func() -> bool: return ada.tables[at].state.game == "chess" and ada.tables[at].match != null and ada.tables[at].match.moves.is_empty(), "another game")
	ada.give_up()
	await until(func() -> bool: return bee.play_of().outcome.get("how") == "gaveUp", "gives up")
	bee.want_game("checkers")
	ada.want_game("checkers")
	await until(func() -> bool: return bee.tables[at].state.game == "checkers" and bee.play_of().outcome.is_empty(), "one more")
	ada.leave()
	await until(func() -> bool: return bee.play_of().outcome.get("how") == "left", "whoever goes back to the menu doesn't keep the other one waiting", LEAVES_WITHIN)
	ada.join()
	await until(func() -> bool: return ada.phase == "playing" and bee.players.has(ada.you), "comes again")
	is_equal(ada.tables[at].state.seats.count(null), 1, "and isn't in the way of themselves")
	ada.get_up()
	bee.get_up()
	await until(func() -> bool: return bee.tables[at].state.seats == [null, null], "they get up")

func cook() -> void:
	await go(ada, spots.byFire)
	await go(bee, spots.beside)
	ada.cook("marshmallow")
	await until(func() -> bool: return bee.players.has(ada.you) and bee.players[ada.you].snack != null, "a marshmallow over the fire")
	await seconds(0.3)
	ada.take_off()
	await until(func() -> bool: return ada.myself().snack.taken != null, "taken off")
	is_equal(Cooking.describe_snack(ada.myself().snack, ada.now()), "raw marshmallow", "too early")
	ada.offer(bee.you)
	await until(func() -> bool: return heard.bee[-1].type == "offer" or heard.bee.any(func(event: Dictionary) -> bool: return event.type == "offer"), "offers it")
	bee.accept(ada.you)
	await until(func() -> bool: return bee.myself().snack != null and ada.myself().snack == null, "and gives it")
	bee.eat()
	await until(func() -> bool: return bee.myself().snack == null, "eaten")
	ada.touch("pat", bee.you)
	await until(func() -> bool: return heard.bee.any(func(event: Dictionary) -> bool: return event.type == "emote" and event.emote == "pat" and event.to == bee.you), "a pat")
	bee.emote("openArms", -1, ada.you)
	await until(func() -> bool: return ada.players[bee.you].emote == "openArms", "open arms")
	ada.touch("hug", bee.you)
	await until(func() -> bool: return heard.ada.any(func(event: Dictionary) -> bool: return event.type == "emote" and event.emote == "hug" and event.id == ada.you), "a hug for both")
	is_equal(bee.myself().emote, null, "and the arms aren't open anymore")
	await go(ada, spots.small)
	ada.kindle()
	await until(func() -> bool: return bee.lit.size() == 1, "another fire burns")
	is_true(bee.burns(bee.lit.keys()[0]) and bee.burns(0) and not bee.burns(99), "that one")

func throw_snowballs() -> void:
	await go(ada, spots.beside)
	ada.make_snowball()
	await until(func() -> bool: return bee.players.has(ada.you) and bee.players[ada.you].snowball, "a snowball")
	var from: Vector3 = Pose.from(ada.myself().pose).place() + Vector3(0, SnowballRules.HIGH, 0)
	ada.throw_snowball(from, SnowballRules.aim_at(from, Pose.from(bee.myself().pose).place() + Vector3(0, 0.4, 0)))
	await until(func() -> bool: return heard.bee.any(func(event: Dictionary) -> bool: return event.type == "throw"), "thrown")
	is_equal(bee.players[ada.you].snowball, false, "and gone")
	await seconds(0.3)
	ada.hit(bee.you)
	await until(func() -> bool: return heard.bee.any(func(event: Dictionary) -> bool: return event.type == "splat" and event.to == bee.you), "hits")

func fish() -> void:
	await go(ada, spots.shore)
	var news := []
	ada.caught.connect(func(what: Dictionary, special: String) -> void: news.append([what, special]))
	ada.cast(spots.fish.x, spots.fish.z)
	await until(func() -> bool: return bee.players[ada.you].fishing != null, "casts a line")
	ada.reel()
	await until(func() -> bool: return news.size() == 1, "too early")
	is_equal(news, [[{}, ""]], "with nothing on it")
	ada.cast(spots.fish.x, spots.fish.z)
	await until(func() -> bool: return heard.ada[-1].type == "bite", "something bites")
	ada.reel()
	await until(func() -> bool: return news.size() == 2, "caught")
	is_true(news[1][0].has("kind") and news[1][1] == "Your first!", "something: %s" % str(news[1]))
	is_equal([bee.players[ada.you].carries, ada.catches.size()], [news[1][0], 1], "for everyone to see, and in the collection")
	is_equal(ada.storage.read_guest().catches, ada.catches, "which is saved")
	ada.release(spots.fish.x, spots.fish.z)
	await until(func() -> bool: return bee.players[ada.you].carries == null, "and let go")

# Whoever loses the connection goes by another id after that, so the camp has to hear once more whom they want to hug
func hold_arms_open() -> void:
	ada.emote("openArms", -1, bee.you)
	var asks := func() -> bool: return heard.bee.any(func(event: Dictionary) -> bool: return event.type == "emote" and event.id == ada.you and event.emote == "openArms" and event.get("to") == bee.you)
	await until(asks, "wants a hug")
	var at := Pose.from(ada.myself().pose)
	await go(ada, { x = at.x, y = at.y, z = at.z }, at.yaw)
	await until(asks, "still does, by the new id")

func lose_the_server() -> void:
	ada.emote("sit")
	bee.emote("openArms", -1, ada.you)
	await until(func() -> bool: return bee.players[ada.you].emote == "sit", "sits")
	print("RESTART THE SERVER")
	await until(func() -> bool: return ada.phase == "reconnecting" and bee.phase == "reconnecting", "the server is gone")
	await until(func() -> bool: return ada.phase == "playing" and bee.phase == "playing" and ada.players.size() == 2 and bee.players.size() == 2, "and back", 30)
	await until(func() -> bool: return bee.players[ada.you].emote == "sit", "still sits")
	is_equal(ada.players[bee.you].emote, null, "but nobody's arms are open for someone who isn't there by that id anymore")
	type(ada, "/respawn")
	await until(func() -> bool: return heard.ada[-1].type == "correct", "back to the fire")
