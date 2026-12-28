extends "res://tests/checks.gd"
# What the computer says about itself. This one has to be Linux; without a card of NVIDIA there's nothing about that.

func run() -> void:
	is_equal(Computer.between({ at = 10.0, main = 5.0, game = 6.0, busy = 100, all = 1000 }, { at = 12.0, main = 6.0, game = 9.0, busy = 200, all = 1400 }), { main = 0.5, threads = 1.5, all = 0.25 }, "what was worked")
	is_equal(Computer.between({}, {}), {}, "nobody knows")
	is_equal(Computer.card_of("83, 60.5, 2715, 153.94, 3564, 16303"), { busy = 0.83, heat = 60.5, clock = 2715.0, power = 153.94, memory = 3564.0, room = 16303.0 }, "a card")
	is_equal(Computer.card_of("83, 60, [N/A], [Not Supported], 3564, 16303"), { busy = 0.83, heat = 60.0, memory = 3564.0, room = 16303.0 }, "one that doesn't know all of it")
	is_equal(Computer.card_of("Failed to initialize NVML"), {}, "no card")
	var users: PackedStringArray = [
		"# gpu         pid   type     sm    mem    enc    dec    jpg    ofa     fb   ccpm    command ",
		"    0       1862   C+G     45      8      -      -      -      -    278      0    kwin_wayland   ",
		"    0       4368     G      9      1      -      -      -      -    349      0    pawfire-test.x8",
		"    0       4368     G      -      -      -      -      -      -    351      0    pawfire-test.x8",
	]
	is_equal(Computer.own_of(users, 1862), { busy = 0.45, memory = 278.0 }, "a program's own part of it")
	is_equal(Computer.own_of(users, 4368), { busy = 0.0, memory = 351.0 }, "the newest line, with nothing to do")
	is_equal(Computer.own_of(users, 278), {}, "one that doesn't use it")
	is_equal(Computer.own_of(["    0       4368     G      -      -      -      -      -      -      -      -    pawfire"], 4368), {}, "or where nobody knows")
	# There's no program with such a high number
	var gone := PackedStringArray(Array(users).map(func(line: String) -> String: return line.replace("1862", "9991862").replace("4368", "9994368")))
	is_equal(Computer.others_of(gone, 9994368), { "kwin_wayland": 0.45 }, "the others that use it")
	is_equal(Computer.others_of(gone, 9991862), { "pawfire-test.x8": 0.09 }, "with the end of the name if nobody knows more")
	var twice: PackedStringArray = ["    0    9994368     G      9      1      -      -      -      -    349      0    a", "    0    9994368     G      3      1      -      -      -      -    349      0    a", "    0    9994369     G      5      1      -      -      -      -    349      0    a"]
	is_equal(Computer.others_of(twice, 1), { "a": 0.14 }, "with the most each had, and all that belong to the same program")
	twice.reverse()
	is_equal(Computer.others_of(twice, 1), { "a": 0.14 }, "in any order")
	is_equal(Computer.average([{ heat = 60.0, card = { busy = 0.5 }, others = { a = 0.4 } }, { heat = 70.0, others = {} }]), { heat = 65.0, card = { busy = 0.5 }, others = { a = 0.2 } }, "the average")
	is_equal(Computer.average([]), {}, "of nothing")
	is_equal(Computer.memory_of(["MemTotal:       32000000 kB", "MemFree:         1000000 kB", "MemAvailable:   20480000 kB", ""]), { used = 11250.0, room = 31250.0 }, "how much memory is in use")
	is_equal(Computer.memory_of([]), {}, "or nobody knows")
	is_equal([16303, 8188, 11264, 10240, 24564, 31719, 15800, 7600].map(Computer.built_in), [16, 8, 11, 10, 24, 32, 16, 8], "how much is built in")
	is_equal(["AMD Ryzen 7 9800X3D 8-Core Processor", "Intel(R) Core(TM) i7-9700K CPU @ 3.60GHz", "13th Gen Intel(R) Core(TM) i5-13600K", "AMD Ryzen 7 7840U with Radeon 780M Graphics"].map(Computer.short_name), ["AMD Ryzen 7 9800X3D", "Intel Core i7-9700K", "13th Gen Intel Core i5-13600K", "AMD Ryzen 7 7840U"], "short names")
	var one := Computer.new()
	root.add_child(one)
	# Keeps one thread busy meanwhile
	var until := Time.get_ticks_msec() + 3400
	while Time.get_ticks_msec() < until:
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 20: pass
		await process_frame
	var now := Computer.now
	print("  ", now)
	is_true(now.main > 0.8 and now.main <= 1.0, "the main thread is busy")
	is_true(now.threads >= now.main - 0.05 and now.threads < 3, "all of them together")
	is_true(now.all > 0.0 and now.all <= 1.0, "the whole computer")
	is_true(now.memory > 20 and now.memory < 4000, "its memory")
	is_true(now.used > now.memory and now.used < now.room, "and that of all programs")
	var driver: int = one._driver.get("pid", 0)
	is_true(not driver or now.get("card", {}).has("busy"), "the card")
	one.queue_free()
	await process_frame
	await process_frame
	OS.delay_msec(100)
	is_true(not driver or not DirAccess.dir_exists_absolute("/proc/%d" % driver) or Computer._first_line("/proc/%d/stat" % driver).get_slice(") ", 1).begins_with("Z"), "nothing goes on after it")
	is_equal(Computer.now, {}, "and nothing is known")
