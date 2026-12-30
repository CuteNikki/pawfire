extends "res://tests/checks.gd"
# What the game says around New Year: its eve is news, the greeting comes at midnight, and Christmas going on isn't news

class Midnight extends NewYear:
	func begins(_now: float, _today := 0.0) -> bool: return true

func run() -> void:
	is_equal(SeasonWords.news("christmas", "newyear"), "New Year's Eve is here", "on December 31")
	is_equal(SeasonWords.news("newyear", "christmas"), "", "Christmas goes on after it")
	is_equal(SeasonWords.news("fall", "christmas"), "Christmas time is here", "but it's news when it comes")
	for before: String in SeasonWords.GOES_ON: is_equal(SeasonWords.news(before, SeasonWords.GOES_ON[before]), "", "what was there before " + before)
	for season: String in Season.SEASONS: is_true(SeasonWords.news("", season) != "", season + " is news on its own")
	midnight()
	at_the_camp()
	in_the_sky()
	await in_the_menu()

# What the player's clock says, as a moment on the calendar
func moment(text: String) -> float:
	return (Time.get_unix_time_from_datetime_string(text) - int(Time.get_time_zone_from_system().bias) * 60) * 1000.0

func midnight() -> void:
	var one := NewYear.new()
	is_equal(one.begins(0, moment("2026-12-31T23:59:58")), false, "not yet")
	is_equal(one.begins(500, moment("2027-01-01T00:00:00")), false, "it looks once a second")
	is_equal(one.begins(1000, moment("2027-01-01T00:00:01")), true, "midnight")
	is_equal(one.begins(2000, moment("2027-01-01T00:00:02")), false, "only once")
	is_equal(NewYear.new().begins(0, moment("2027-01-01T00:00:01")), false, "nobody is greeted who opens the game later")
	one.begins(3000, moment("2026-12-31T23:59:00"))
	is_equal(one.begins(4000, moment("2027-01-01T00:00:00")), false, "nor again when the clock was set back")
	var asleep := NewYear.new()
	asleep.begins(0, moment("2026-12-31T20:00:00"))
	is_equal(asleep.begins(1000, moment("2027-01-03T09:00:00")), false, "nor when the computer wakes up days later")
	var dozed := NewYear.new()
	dozed.begins(0, moment("2026-12-31T23:59:00"))
	is_equal(dozed.begins(1000, moment("2027-01-01T00:00:40")), true, "but it still is right after midnight")
	var late := NewYear.new()
	late.begins(0, moment("2026-12-31T23:59:00"))
	is_equal(late.begins(1000, moment("2027-01-01T08:10:00")), false, "nor on the next morning")
	late.begins(2000, moment("2026-12-31T23:59:59"))
	is_equal(late.begins(3000, moment("2027-01-01T00:00:01")), false, "and that isn't made up for later")
	var wrong := NewYear.new()
	wrong.begins(0, moment("1970-01-01T00:00:10"))
	is_equal(wrong.begins(1000, moment("2027-01-01T15:00:00")), false, "nor when the clock is only set by then")

func at_the_camp() -> void:
	var session := Session.new(Storage.new("user://test-new-year"), "http://127.0.0.1:1")
	root.add_child(session)
	var said := func() -> Array: return session.chat.lines.map(func(line: Dictionary) -> String: return "".join(line.parts.map(func(part: Dictionary) -> String: return part.text)))
	session.camp = { season = { season = "christmas" } }
	session.apply({ type = "season", id = null, campSeason = { season = "newyear" }, change = "newyear" })
	is_equal(said.call(), ["New Year's Eve is here"], "the server's news")
	session.apply({ type = "season", id = null, campSeason = { season = "christmas" }, change = "christmas" })
	is_equal(said.call().size(), 1, "nothing about Christmas")
	var began: Array[float] = []
	session.year_began.connect(func(_now: float, at: float) -> void: began.append(at))
	var sounds: Array[StringName] = []
	session.sound_wanted.connect(func(sound: StringName, _pitch: float) -> void: sounds.append(sound))
	session.step()
	is_equal(began.size(), 0, "no fireworks of one's own before that")
	session.new_year = Midnight.new()
	session.step()
	is_equal(began.size(), 1, "which goes along with fireworks")
	is_equal(sounds, [&"won"], "and with a sound")
	is_true(began[0] <= session.clock.time() and began[0] > session.clock.time() - 15 * NewYear.MINUTE - 1000.0, "for a year that just began")
	is_equal(said.call()[-1], "Happy New Year!", "everyone at a camp is greeted")
	session.camp = {}
	session.step()
	is_equal(said.call().size(), 2, "but not in the menu")
	is_equal([began.size(), sounds.size()], [1, 1], "nor are there fireworks or a sound")
	is_near(NewYear.since_midnight(moment("2027-01-01T00:01:10")), 70000.0, "how long ago midnight was", 0.01)
	session.free()

# Goes on until then, a picture every so many ms, and returns how bright the island was lit meanwhile
func _watch(fireworks: Fireworks, from: float, until: float) -> Array[float]:
	var bright: Array[float] = []
	var now := from
	while now < until:
		fireworks.update(now, 1.0)
		bright.append(fireworks.light.get_luminance())
		now += 20.0
	return bright

# How often it got brighter or darker by a certain amount
func _swings(bright: Array[float], by: float) -> int:
	var count := 0
	var turned := bright[0]
	var rises := true
	for one in bright:
		if (one > turned) == rises: turned = one
		elif absf(one - turned) > by:
			count += 1
			rises = not rises
			turned = one
	return count

func in_the_sky() -> void:
	const AT := 1000000.0
	const SHOWN := 13000.0
	var fireworks := Fireworks.new()
	var other := Fireworks.new()
	_watch(fireworks, AT - 10000.0, AT)
	var before := fireworks.rockets.filter(func(one: Fireworks.Rocket) -> bool: return one.at < AT and one.at > AT - 3000.0)
	is_true(before.size() > 0, "some are in the air already")
	fireworks.greet(AT + 100.0, AT)
	other.greet(AT + 900.0, AT)
	fireworks.update(AT + 120.0, 1.0)
	var there := fireworks.rockets.map(func(one: Fireworks.Rocket) -> float: return one.at)
	is_true(before.all(func(one: Fireworks.Rocket) -> bool: return one.at in there), "and stay there")
	var row := fireworks._midnight
	is_true(row[0].at - AT < 2000.0 and row[-1].at - row[0].at > 5000.0 and row[-1].at - row[0].at < 8000.0, "the row goes up right after midnight, for some seconds")
	is_equal(row.map(func(one: Fireworks.Rocket) -> Array: return [one.at, one.spot]), other._midnight.map(func(one: Fireworks.Rocket) -> Array: return [one.at, one.spot]), "the same for all whose clocks say the same")
	is_true(row.all(func(one: Fireworks.Rocket) -> bool: return one.is_big), "all of them are big")
	# Half of what a camera sees to the sides
	const SEES := 0.6
	for i in 16:
		var ahead := row.filter(func(one: Fireworks.Rocket) -> bool: return absf(angle_difference(one.way, i * TAU / 16)) < SEES)
		is_true(ahead.size() >= 3, "whoever looks that way sees several of them: %d" % i)
	var in_row := _watch(fireworks, AT + 5000.0, AT + 5500.0)
	is_true(in_row.max() > 0.0 and fireworks.rockets.filter(func(one: Fireworks.Rocket) -> bool: return one.at >= row[0].at).all(func(one: Fireworks.Rocket) -> bool: return one in row), "nothing else goes up meanwhile")
	_watch(fireworks, AT + 5500.0, AT + 25000.0)
	is_true(not fireworks.rockets.is_empty() and not fireworks.rockets.any(func(one: Fireworks.Rocket) -> bool: return one in row), "the show goes on after that, without them")
	# Its light doesn't jump more often than it does anyway
	var usual := 0
	for i in 20: usual = maxi(usual, _swings(_watch(fireworks, AT + i * SHOWN, AT + (i + 1) * SHOWN), 0.03))
	fireworks.greet(AT * 2.0, AT * 2.0)
	is_true(_swings(_watch(fireworks, AT * 2.0, AT * 2.0 + SHOWN), 0.03) <= usual, "no more flashes than usual")
	fireworks.greet(AT * 3.0, AT * 3.0)
	fireworks.update(AT * 3.0 + 4000.0, 1.0, 1.0, false)
	is_true(fireworks.rockets.all(func(one: Fireworks.Rocket) -> bool: return one.at < AT * 3.0 + 4000.0), "the rest of the row stays away when New Year ends meanwhile")
	# A browser that showed nothing for a while still has the sky's clock of then
	var heaven := Heaven.new()
	heaven.fireworks = other
	heaven.now = AT
	heaven.greet(AT + 40000.0, AT + 1000.0)
	is_true(other._midnight[0].at >= AT + 40000.0, "all of the row goes up for someone who comes back late")
	heaven.free()
	# With `began` on the clock of a server that starts again right after that
	other.update(AT, 1.0)
	other.greet(AT, AT)
	other.update(1000.0, 1.0)
	other.update(AT + 5000.0, 1.0)
	is_true(not other.rockets.is_empty() and not other.rockets.any(func(one: Fireworks.Rocket) -> bool: return one.at == row[0].at), "the row doesn't go up again hours after the server was started anew")
	# The same while it's day at the camp
	other.update(AT, 1.0)
	other.update(AT + 60000.0, 0.0)
	other.greet(AT + 60000.0, AT + 60000.0)
	other.update(AT + 30000.0, 0.0)
	other.update(AT + 65000.0, 1.0)
	is_equal(other._midnight.size(), 0, "nor if it was day at midnight")
	fireworks.free()
	other.free()

# The sky's clock goes on there, or fireworks would stand still for someone who picked the night
func in_the_menu() -> void:
	var session := Session.new(Storage.new("user://test-new-year"), "http://127.0.0.1:1")
	root.add_child(session)
	var world := World.new(session)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(world)
	world._follow_sky()
	var before := world.heaven.now
	await create_timer(0.1).timeout
	world._follow_sky()
	is_true(world.heaven.now > before, "the sky's clock goes on in the menu")
	world.free()
	session.free()
