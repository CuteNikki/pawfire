extends "res://tests/checks.gd"
# What the graphs about how well the game runs are made of

func run() -> void:
	RunGraph.clear()
	is_equal(RunGraph.known(&"ping"), [] as Array[StringName], "nothing at first")
	for i in 10: RunGraph.note(i, { ping = 3.0 + i, processor = 1.0, ram = 400.0 })
	is_equal(RunGraph.known(&"work"), [&"processor"] as Array[StringName], "only what someone knows")
	is_equal([RunGraph.end_of(&"ping"), RunGraph.end_of(&"work"), RunGraph.end_of(&"memory")], [15.0, 2.0, 500.0], "where they end")
	RunGraph.note(10, { ping = 480.0 })
	is_equal(RunGraph.end_of(&"ping"), 500.0, "with a spike")
	# Unknown for a while, and then again
	for i in 5: RunGraph.note(11 + i, { ping = -1.0 })
	RunGraph.note(16, { ping = 5.0 })
	var pieces := RunGraph.pieces(&"ping", 500, Vector2(240, 32), 16)
	is_equal(pieces.map(func(piece: PackedVector2Array) -> int: return piece.size()), [11, 1], "a hole")
	is_equal([pieces[1][0].x, pieces[0][0].x], [240.0, 208.0], "the newest at the right")
	is_true(pieces[0][10].y < 3 and pieces[1][0].y > 28, "more is higher")
	RunGraph.note(200, { ping = 5.0 })
	is_equal([RunGraph.times.size(), RunGraph.end_of(&"ping"), RunGraph.known(&"memory").size()], [1, 10.0, 0], "old ones go")
	RunGraph.forget(&"ping")
	RunGraph.note(201, { ping = 7.0 })
	is_equal(RunGraph.pieces(&"ping", 10, Vector2(240, 32), 201).map(func(piece: PackedVector2Array) -> int: return piece.size()), [1], "forgotten")
	RunGraph.clear()
