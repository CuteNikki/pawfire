extends "res://tests/checks.gd"
# What the game says around New Year: its eve is news, the greeting comes at midnight, and Christmas going on isn't news

func run() -> void:
	is_equal(SeasonWords.news("christmas", "newyear"), "New Year's Eve is here", "on December 31")
	is_equal(SeasonWords.news("newyear", "christmas"), "", "Christmas goes on after it")
	is_equal(SeasonWords.news("fall", "christmas"), "Christmas time is here", "but it's news when it comes")
	for before: String in SeasonWords.GOES_ON: is_equal(SeasonWords.news(before, SeasonWords.GOES_ON[before]), "", "what was there before " + before)
	for season: String in Season.SEASONS: is_true(SeasonWords.news("", season) != "", season + " is news on its own")
	midnight()
	at_the_camp()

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
	var asleep := NewYear.new()
	asleep.begins(0, moment("2026-12-31T20:00:00"))
	is_equal(asleep.begins(1000, moment("2027-01-03T09:00:00")), false, "nor when the computer wakes up days later")

func at_the_camp() -> void:
	var session := Session.new(Storage.new("user://test-new-year"), "http://127.0.0.1:1")
	root.add_child(session)
	var said := func() -> Array: return session.chat.lines.map(func(line: Dictionary) -> String: return "".join(line.parts.map(func(part: Dictionary) -> String: return part.text)))
	session.new_year._year = CampTime.local_date().year - 1
	session.new_year._looks_at = 0.0
	session.camp = { season = { season = "christmas" } }
	session.apply({ type = "season", id = null, campSeason = { season = "newyear" }, change = "newyear" })
	is_equal(said.call(), ["New Year's Eve is here"], "the server's news")
	session.apply({ type = "season", id = null, campSeason = { season = "christmas" }, change = "christmas" })
	is_equal(said.call().size(), 1, "nothing about Christmas")
	session.free()
