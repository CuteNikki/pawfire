extends "res://tests/checks.gd"
# godot --headless --audio-driver Dummy --path . --script tests/quality.gd: how the quality takes care of itself

const WANTED := QualityKeeper.SMOOTH

func run() -> void:
	var places := [&"high", &"medium", &"low"].map(func(name: StringName) -> int: return Settings.levels.find(Settings.QUALITIES[name]))
	is_equal(places, [0, 3, Settings.levels.size() - 1], "All three qualities are among the levels")
	for i in Settings.levels.size(): is_equal(Settings.levels.find(Settings.levels[i]), i, "Level %d is like no other" % i)

	is_equal(play(func(level: int, _minute: float) -> float: return 144.0 + level * 20), [0], "A fast computer is left alone")
	var goes_down := play(func(level: int, _minute: float) -> float: return 38.0 + level * 6)
	is_equal(goes_down[-1], 2, "It goes down until it's smooth, and stays there")
	is_true(goes_down.size() < 12, "It tries more less and less often: %s" % [goes_down])
	is_equal(play(func(level: int, _minute: float) -> float: return 8 * 1.3 ** level)[-1], Settings.levels.size() - 1, "A very slow one goes as low as it can")
	var no_help := play(func(_level: int, _minute: float) -> float: return 30.0, 20)
	is_equal(no_help[-1], 0, "It goes back if less to draw doesn't help")
	is_true(no_help.size() < 25, "And it hardly tries again: %d times" % no_help.size())
	var crowd := func(level: int, minute: float) -> float: return (34.0 if minute > 1 and minute < 3 else 70.0) + level * 9
	is_equal(play(crowd, 2.9)[-1], 2, "It goes down for a crowd")
	is_equal(play(crowd, 8)[-1], 0, "It goes up again once the crowd is gone")
	is_equal(play(func(_level: int, _minute: float) -> float: return 60.0, 5, 6, 3).min(), 3, "It never goes above what suits the device")

	is_near(QualityKeeper.smoothness(second(60)), 60, "A smooth second", 0.01)
	is_near(QualityKeeper.smoothness(second(20)), 20, "A slow second", 0.01)
	is_near(QualityKeeper.smoothness(second(60, [400.0, 280.0])), 60, "A second in which the game stopped twice is as smooth as the rest of it", 0.01)
	is_near(QualityKeeper.smoothness(PackedFloat32Array([2900.0])), 1000 / 2900.0, "One frame is all there is to go by", 0.01)
	is_true(QualityKeeper.smoothness(second(60, Array(second(30)))) < WANTED, "Many frames that are a little too long do count")
	is_equal(QualityKeeper.smoothness([]), 0.0, "Nothing was drawn")
	var stops := play(func(_level: int, minute: float) -> float: return QualityKeeper.smoothness(second(60, [300.0] if int(minute * 60) % 2 else [])), 5, 3, 3)
	is_equal(stops, [3], "A phone that stops every other second, and is smooth in between, keeps its quality")

# A second with that many frames, and some more
func second(frames: int, more := []) -> PackedFloat32Array:
	var all: PackedFloat32Array = []
	for i in frames: all.append(1000.0 / frames)
	all.append_array(PackedFloat32Array(more))
	return all

# Plays for some minutes with as many frames as there are for a level by then, and returns all the levels
func play(frames_at: Callable, minutes := 5.0, start := 0, best := 0) -> Array:
	var keeper := QualityKeeper.new()
	keeper.level = start
	keeper.best = best
	var levels := [start]
	for i in int(minutes * 60):
		var next := keeper.add(frames_at.call(levels[-1], i / 60.0), WANTED)
		if next >= 0: levels.append(next)
	keeper.free()
	return levels
