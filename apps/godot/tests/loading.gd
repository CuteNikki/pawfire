extends "res://tests/checks.gd"
# Whether the loading screen counts everything as one, and never goes back, and whether it waits for all shaders that it wants

func run() -> void:
	_counts()
	_waits()

func _counts() -> void:
	var screen := LoadingScreen.new()
	LoadingScreen.part = 0.0
	screen.tell(0.5, "Preparing shaders")
	is_equal(screen.words(), "Preparing shaders, 50%", "it says what it's doing and how far everything is")
	screen.tell(0.3, "Putting up the camp")
	is_equal(screen.words(), "Putting up the camp, 50%", "what comes next goes on from there")
	screen.tell(0.96, "Putting up the camp")
	is_equal(screen.words(), "Putting up the camp, 96%", "and up")
	LoadingScreen.part = 0.0
	screen.free()

func _waits() -> void:
	BrowserPage.waits_for_usual = false
	is_equal(BrowserPage._how_many(&"gently"), &"first", "only what the menu shows comes first")
	is_equal(BrowserPage._how_many(&"usual"), &"usual", "then what most come by")
	is_equal(BrowserPage._how_many(&"gently"), &"usual", "which the season's things don't cut short when they come after that")
	FrameReport.arrived_after = 1
	is_equal(BrowserPage._how_many(&"gently"), &"all", "all of them until the first press")
	BrowserPage.is_covered = false
	is_equal(BrowserPage._how_many(&"gently"), &"gently", "and a few at a time while someone plays")
	FrameReport.arrived_after = 0
	BrowserPage.is_covered = true
	BrowserPage.waits_for_usual = false
