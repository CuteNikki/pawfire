extends "res://tests/checks.gd"
# Whether the loading screen counts everything as one, and never goes back

func run() -> void:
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
