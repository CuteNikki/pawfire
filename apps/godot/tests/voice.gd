extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/voice.gd: who hears whom, and when the microphone is on. Real voices
# are in tools/voice/check.ts.

# Remembers what it was told, and says what the test wants
class Told extends VoiceLine:
	var wants: Wants
	func apply(now: Wants) -> void:
		wants = now
		for name in now.rooms: if not now.rooms[name].url: states[name] = State.new()

var session: Session
var voice: Voice
var line := Told.new()
var there := {}
var sounds: Array[StringName] = []

const PASS := { url = "ws://nowhere", token = "one", listensOnly = false, unseen = false }

func run() -> void:
	distances()
	root.add_child(Camera3D.new())
	session = Session.new(Storage.new("user://test-voice"))
	root.add_child(session)
	session.update({ you = "me", camp = { about = { voice = true } } })
	voice = Voice.new(session, line)
	voice.places = func() -> Dictionary: return there.duplicate()
	root.add_child(voice)
	Sounds.the().played.connect(func(name: StringName, _volume: float, _pitch: float, _place: Variant) -> void: sounds.append(name))
	Sounds.listen(Vector3.ZERO, 0.0)
	await process_frame
	await process_frame
	await close_by()
	await the_key()
	open_microphone()
	loudness()
	party()
	await trying()
	gone()
	without()
	session.free()

func distances() -> void:
	var is_near_at := func(away: float, before: Array, distance: float, from: float, until: float) -> bool:
		var known := {}
		for one: String in before: known[one] = true
		return Hearing.who_is_near(Vector3.ZERO, { ben = Vector3(away, 0, 0) }, known, distance, from, until).has("ben")
	var gets := is_near_at.bind(20.0, Hearing.GETS_FROM, Hearing.GETS_UNTIL)
	is_equal([gets.call(21, []), gets.call(25, []), gets.call(25, ["ben"]), gets.call(27, ["ben"])], [true, false, true, false], "voices are sent before they can be heard, and a bit longer")
	var sends := is_near_at.bind(5.0, Hearing.SENDS_FROM, Hearing.SENDS_UNTIL)
	is_equal([sends.call(4.9, []), sends.call(5, []), sends.call(5.5, []), sends.call(5.5, ["ben"]), sends.call(6.1, ["ben"])], [true, false, false, true, false], "nobody gets a voice from further away than its owner wants")
	is_equal([0.0, 0.001, 0.3, 1.0].map(Hearing.fill_for), [0, 0, 1, 1], "a meter is empty in silence and full with a loud voice")
	is_true(Hearing.fill_for(0.03) > 0.3 and Hearing.fill_for(0.03) < 0.7, "half full in between")
	is_equal([1.0, 1.5, 10.75, 20.0, 30.0].map(Hearing.fading.bind(20.0)), [1, 1, 0.5, 0, 0], "voices get quieter evenly")

func room(name := Voice.NEAR) -> VoiceLine.Chat: return line.wants.rooms[name]
func hears(name := Voice.NEAR) -> Array:
	var all := room(name).hears.keys()
	all.sort()
	return all

func close_by() -> void:
	there = { ben = Vector3(5, 0, 0), mia = Vector3(22, 0, 0), tom = Vector3(40, 0, 0), eve = Vector3(2, 0, 0) }
	session.update({ friends = { unheard = { eve = true }, friends = [], blocked = [] } })
	voice.enter(Voice.NEAR, PASS)
	is_equal(room().url, PASS.url, "in the chat of the camp")
	is_equal([hears(), Array(room().sends)], [["ben", "mia"], ["ben"]], "only those close by, and nobody who is blocked")
	is_equal(voice.channels[Voice.NEAR], { is_connected = false, is_on = false, listens_only = false, unseen = false }, "on the way")
	voice.press(Voice.NEAR, true)
	is_true(not room().talks, "nobody can talk before it's connected")
	line.state_of(Voice.NEAR).is_connected = true
	voice.step()
	is_true(voice.channels[Voice.NEAR].is_connected, "connected")
	voice.change({ &"hears_until": 40, &"heard_until": 5 })
	voice.step()
	is_equal([hears(), Array(room().sends), line.wants.silent_at], [["ben", "mia", "tom"], ["ben"], 40], "as far as the settings say")
	there.ben = Vector3(5.5, 0, 0)
	voice.step()
	is_equal(Array(room().sends), ["ben"], "a bit longer")
	there.ben = Vector3(7, 0, 0)
	voice.step()
	is_equal(Array(room().sends), [], "but not further")
	line.state_of(Voice.NEAR).levels = { ben = 0.1, mia = 0.001 }
	voice.step()
	is_equal([voice.heard.ben.talks, voice.heard.mia.talks], [true, false], "who talks")
	line.state_of(Voice.NEAR).levels = { ben = 0.0 }
	voice.step()
	is_equal([voice.heard.ben.talks, voice.heard.has("mia")], [true, false], "there are gaps between words")
	await create_timer(0.5).timeout
	is_true(not voice.heard.ben.talks, "and then nobody talks")

func the_key() -> void:
	sounds.clear()
	voice.press(Voice.NEAR, true)
	voice.step()
	is_true(room().talks, "the key is down")
	line.state_of(Voice.NEAR).is_on = true
	line.level = 0.2
	voice.step()
	is_equal([sounds, voice.heard.has("me"), voice.channels[Voice.NEAR].is_on], [[&"talk_on"], true, true], "the player talks")
	voice.press(Voice.NEAR, false)
	voice.step()
	is_true(room().talks, "the end of the last word")
	await create_timer(0.25).timeout
	is_true(not room().talks, "the key is up")
	line.state_of(Voice.NEAR).is_on = false
	voice.step()
	is_equal([sounds, voice.heard.has("me")], [[&"talk_on", &"talk_off"], false], "and it's off")
	voice.press(Voice.NEAR, true)
	voice.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await create_timer(0.25).timeout
	is_true(not room().talks, "nobody talks from another window")
	var lines := session.chat.lines.size()
	voice.press(Voice.NEAR, true)
	voice.step()
	line.state_of(Voice.NEAR).has_failed = true
	voice.step()
	line.state_of(Voice.NEAR).has_failed = false
	voice.step()
	is_equal([room().talks, session.chat.lines.size() - lines], [false, 1], "without a microphone it says so once")
	session.update({ bars = { voice = { reason = "spam", note = "", until = null } } })
	voice.press(Voice.NEAR, true)
	voice.step()
	is_equal([room().talks, session.chat.lines.size() - lines], [false, 2], "who may not talk is told why")
	session.update({ bars = {} })

func open_microphone() -> void:
	voice.change({ &"microphone": &"open" })
	voice.step()
	is_true(room().talks, "an open microphone is on")
	voice.press(Voice.NEAR, true)
	voice.press(Voice.NEAR, false)
	voice.step()
	is_true(not room().talks, "the key turns it off")
	voice.toggle(Voice.NEAR)
	voice.step()
	is_true(room().talks, "and on")
	voice.change({ &"microphone": &"push" })
	voice.step()
	is_true(not room().talks, "without an open one it's off")
	voice.toggle(Voice.NEAR)
	voice.step()
	is_true(room().talks, "the button works without holding it")
	voice.toggle(Voice.NEAR)

func loudness() -> void:
	voice.change({ &"voice_volume": 50, &"main_volume": 50 })
	session.update({ muted = { mia = true }, volumes = { ben = 200 } })
	voice.step()
	is_equal([room().hears.ben, room().hears.mia, room().hears.tom], [1.0, 0.0, 0.5], "how loud everyone is")
	is_near(line.wants.loudness, 0.25, "and all of them")
	line.state_of(Voice.NEAR).levels = { mia = 0.1 }
	voice.step()
	is_equal([voice.heard.mia.talks, voice.heard.mia.is_silenced], [true, true], "it shows that they talk")
	voice.change({ &"background": &"nothing" })
	Sounds.set_away(true)
	voice.step()
	is_near(line.wants.loudness, 0.0, "nothing from another window")
	Sounds.set_away(false)
	voice.step()
	is_near(line.wants.loudness, 0.25, "until they are back")

func party() -> void:
	session.update({ party = { you = "m1", leader = "m1", members = [{ id = "m1", player = "me" }, { id = "m2", player = "tom" }, { id = "m3", player = null }] } })
	var its := PASS.merged({ party = "p", member = "m1", token = "two" }, true)
	voice.enter(Voice.PARTY, its)
	line.state_of(Voice.PARTY).is_connected = true
	voice.step()
	is_equal([hears(Voice.PARTY), Array(room(Voice.PARTY).sends), room(Voice.PARTY).is_placed], [["m2", "m3"], ["m2", "m3"], false], "everyone in the party, wherever they are")
	line.state_of(Voice.PARTY).levels = { m2 = 0.2, m3 = 0.0 }
	voice.step()
	is_equal([voice.in_party.m2.talks, voice.heard.tom.talks], [true, true], "who is here too")
	voice.enter(Voice.PARTY, its.merged({ token = "three" }, true))
	is_equal(room(Voice.PARTY).token, "two", "it goes on from camp to camp")
	voice.press(Voice.PARTY, true)
	voice.step()
	is_equal([room().talks, room(Voice.PARTY).talks], [false, true], "only to the party")
	voice.leave(Voice.PARTY)
	is_equal([room(Voice.PARTY).url, voice.channels[Voice.PARTY]], ["", {}], "out of it")

func trying() -> void:
	line.level = -1.0
	var answers := []
	var ask := func() -> void: answers.append(await voice.try_microphone(true))
	ask.call()
	is_equal([line.wants.is_tested, answers], [true, []], "the browser asks the player")
	line.level = 0.1
	await create_timer(0.1).timeout
	is_equal([answers, voice.my_level() > 0.5], [[true], true], "there is a microphone")
	voice.try_microphone(false)
	is_true(not line.wants.is_tested, "it's over")
	line.level = -1.0
	line.has_failed = true
	is_equal(await voice.try_microphone(true), false, "there is none")
	line.has_failed = false

# Where there's no plugin
func without() -> void:
	var none := VoiceLine.new()
	none.carries = false
	var silent := Voice.new(session, none)
	root.add_child(silent)
	silent.enter(Voice.NEAR, PASS)
	is_equal(silent.channels[Voice.NEAR], {}, "nothing to see of a voice chat that can't be")
	silent.free()

func gone() -> void:
	line.state_of(Voice.NEAR).is_lost = true
	voice.step()
	is_true(not voice.channels[Voice.NEAR].is_connected, "the server is gone")
	voice.step()
	is_equal(room().url, "", "it waits for a moment")
	voice._rooms[Voice.NEAR]._again_at = 0.0
	voice.step()
	is_equal(room().url, PASS.url, "and tries again")
	voice.change({ &"voice": false })
	voice.step()
	is_equal(room().url, "", "not with the voice chat turned off")
	voice.change({ &"voice": true })
	voice.enter(Voice.NEAR, PASS.merged({ listensOnly = true }, true))
	line.state_of(Voice.NEAR).is_connected = true
	voice.step()
	voice.press(Voice.NEAR, true)
	voice.step()
	is_true(not room().talks, "guests only listen")
	# Those who look after the game aren't guests
	var why := func(entry: Dictionary, hidden: bool) -> String:
		session.update({ ghost = { hidden = hidden, flying = false } })
		voice.enter(Voice.NEAR, PASS.merged(entry, true))
		voice.press(Voice.NEAR, true)
		return session.chat.lines[-1].parts[0].text
	is_equal([why.call({ listensOnly = true }, false), why.call({ listensOnly = true }, true), why.call({ listensOnly = true, unseen = true }, true)], [
		"Guests can only listen. Sign in from the menu to talk", "You can't talk while nobody sees you", "You can't talk while you listen without being seen",
	], "why they can't talk")
	session.update({ ghost = { hidden = false, flying = false } })
	voice.leave(Voice.NEAR)
	is_equal([room().url, voice.heard], ["", {}], "nobody is left")
	# A full camp
	there = {}
	for i in 99: there[str(i)] = Vector3(i % 10, 0, i / 10.0)
	voice.enter(Voice.NEAR, PASS)
	var from := Time.get_ticks_usec()
	for i in 100: voice.step()
	print("  a step in a full camp takes %.2f ms" % ((Time.get_ticks_usec() - from) / 100000.0))
