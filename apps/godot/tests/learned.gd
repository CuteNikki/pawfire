extends "res://tests/checks.gd"
# Hints are for those who don't know yet: three for someone's first minutes, one after the other, and the others only a few times

class Someone extends UiExample:
	var goes := &""
	var plays := ""
	var throws := false
	func pace() -> StringName: return goes
	func current_emote() -> String: return plays
	func is_throwing() -> bool: return throws
	var swims := false
	func is_on_foot() -> bool: return not swims

var ui: GameUi
var someone := Someone.new()

func run() -> void:
	Ui.game = someone
	someone.fill("guest", "playing")
	UiState.the.change({ &"snowball": &"", &"offer": {}, &"neighbor": {} })
	_start_anew(true)
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(&"keys")
	await _settle()
	await _first_minutes()
	await _knows_already()
	await _snowballs()
	await _gets_up()
	await _everywhere()
	_keeps_it()
	ui.queue_free()
	_start_anew(true)

func _start_anew(is_new: bool) -> void:
	for file: String in [Learned.FILE, Learned.THREW]: if FileAccess.file_exists(file): DirAccess.remove_absolute(file)
	Learned.forget_all()
	Learned.begin(is_new)

func _row() -> HintRow: return ui.hud.find_children("*", "HintRow", true, false)[0]

func _settle() -> void: for i in 3: await process_frame

# So many seconds go by for the hints
func _pass(seconds: float) -> StringName:
	for i in roundi(seconds / HintRow.TICK): _row().step(HintRow.TICK)
	return _row()._shown()

# What's written there
func _reads() -> String:
	await _settle()
	var words := _row().find_children("*", "Label", true, false)
	return words.back().text if words else ""

func _first_minutes() -> void:
	is_equal(_pass(0.5), &"", "nothing at once")
	is_equal(_pass(1.5), &"walk", "how to walk, first")
	await _settle()
	HudButton.are_covered = true
	_row().rerender()
	await _settle()
	is_true(_pass(30) == &"" and _row().find_children("*", "Label", true, false).is_empty(), "not in the benchmark, where they would be drawn for nobody")
	HudButton.are_covered = false
	_row().rerender()
	await _settle()
	is_equal(_row()._shown(), &"walk", "it's still to come after that")
	var words := _row().find_children("*", "Label", true, false).map(func(one: Label) -> String: return one.text)
	is_equal(words, ["W", "A", "S", "D", "Walk"], "with the player's keys")
	ui.set_device(&"touch")
	is_equal(HintRow.words(&"walk")[1], "Drag here to walk", "for fingers")
	ui.set_device(&"pad")
	is_equal(HintRow.words(&"run")[1], "Run", "for a controller")
	ui.set_device(&"keys")
	someone.goes = &"walk"
	is_equal(_pass(1), &"", "goes away once it's done")
	is_equal(_pass(2), &"", "takes its time for the next one")
	is_equal(_pass(3), &"run", "how to run")
	someone.goes = &"run"
	someone.plays = "sit"
	is_equal(_pass(1), &"", "done as well")
	someone.plays = ""
	is_equal(_pass(9), &"emotes", "and what else there is, also for those who sat down on a log")
	ui.hud.open_wheel(&"emotes")
	await _settle()
	ui.hud._wheel.close()
	is_equal(await _reads(), "", "not once more when the wheel closes")
	is_equal(_pass(60), &"", "that's all of them")
	someone.goes = &""
	Learned.master(&"up")
	is_true(not _row()._has_more(), "nobody waits for more")
	# Whoever does nothing isn't told for good
	_start_anew(true)
	Learned.master(&"up")
	_row()._went = { &"walk": 0.0, &"run": 0.0 }
	var seen := {}
	for i in 600: seen[_pass(0.25)] = true
	is_equal(seen.keys().size(), 4, "each of them for a while: %s" % [seen.keys()])
	is_true(not _row()._has_more(), "and never again")

func _knows_already() -> void:
	_start_anew(false)
	is_equal(_pass(60), &"", "nothing for those who have played before")

func _snowballs() -> void:
	ui.hud.rerender()
	await _settle()
	var times := 0
	for i in 20:
		UiState.the.change({ &"snowball": &"near" })
		await _settle()
		var is_there := _pass(1) == &"snowball"
		times += int(is_there)
		if is_there:
			is_equal(await _reads(), "Make a snowball", "how to make one")
			is_equal(_pass(HintRow.SNOW_LASTS), &"", "only for a moment")
			is_equal(await _reads(), "", "and then it's gone from the screen")
		_pass(HintRow.SNOW_RESTS)
		UiState.the.change({ &"snowball": &"" })
	is_equal(times, Learned.ENOUGH, "a few times, and no more")
	UiState.the.change({ &"snowball": &"held" })
	is_equal(_row()._shown(), &"throw", "how to throw the first one")
	UiState.the.change({ &"snowball": &"near" })
	UiState.the.change({ &"snowball": &"held" })
	is_equal(_pass(1), &"throw", "still, for those who put it down instead")
	someone.throws = true
	is_equal(_pass(HintRow.TICK), &"", "and then they know")
	someone.throws = false
	UiState.the.change({ &"snowball": &"" })

# A log or the ground says nothing itself about how to get off it again
func _gets_up() -> void:
	_start_anew(false)
	for time in Learned.ENOUGH:
		someone.plays = ["sit", "lieLeft", "sleep"][time]
		is_equal(_pass(1), &"", "not at once, time %d" % (time + 1))
		is_equal(_pass(2), &"up", "how to get up, time %d" % (time + 1))
		is_equal(_pass(HintRow.UP_LASTS), &"", "for a moment, time %d" % (time + 1))
		is_equal(_pass(20), &"", "and only once, time %d" % (time + 1))
		someone.plays = ""
		_pass(1)
	someone.plays = "sit"
	is_equal(_pass(5), &"", "they know by then")
	_start_anew(false)
	is_equal(_pass(5), &"up", "someone else doesn't")
	someone.plays = "wave"
	is_equal(_pass(HintRow.TICK), &"", "gone once they are up")
	someone.plays = ""
	# The first log is by the fire, where someone new still reads how to run
	_start_anew(true)
	_row()._went = { &"walk": 0.0, &"run": 0.0 }
	Learned.master(&"walk")
	is_equal(_pass(9), &"run", "someone new, who only walks")
	someone.plays = "sit"
	is_equal(_pass(3), &"up", "getting up comes before running")
	is_equal(await _reads(), "Get up", "to be read")
	is_equal(_pass(HintRow.UP_LASTS), &"", "nobody runs from there")
	is_equal(await _reads(), "", "so that isn't said yet")
	is_equal(_pass(HintRow.LASTS * 2), &"", "however long they sit")
	someone.plays = ""
	is_equal(_pass(1), &"run", "it's still to come")
	is_equal(await _reads(), "Run", "and takes its place")
	is_equal(_pass(12), &"run", "for as long as ever")
	# Neither is there time to read anything while someone swims, struggles and washes ashore
	someone.swims = true
	is_equal(_pass(HintRow.LASTS * 2), &"", "nor from the water")
	someone.swims = false
	is_equal(_pass(1), &"run", "it goes on after that")
	ui.chat.open()
	_pass(HintRow.LASTS * 2)
	ui.chat.close()
	is_equal(_pass(1), &"run", "nor does any time go by while they write")
	is_equal(_pass(4), &"", "then it's over")
	someone.swims = true
	_pass(HintRow.BEFORE[2] * 2)
	someone.swims = false
	is_equal(_pass(1), &"", "and the next one takes its time on land")
	is_equal(_pass(HintRow.BEFORE[2]), &"emotes", "what else there is")
	is_equal(_pass(HintRow.LASTS), &"", "is the last one")
	# Snow is by the water, too
	UiState.the.change({ &"snowball": &"near" })
	is_equal(_pass(1), &"snowball", "how to make a snowball")
	someone.plays = "sit"
	is_equal(_pass(3), &"up", "one at a time")
	is_equal(_pass(HintRow.UP_LASTS * 2), &"", "with nothing to bend down for on a log")
	someone.plays = ""
	is_equal(_pass(1), &"snowball", "and still there after that")
	is_equal(Learned._times["snowball"], 1, "which counts once")
	ui.set_device(&"touch")
	_pass(HintRow.SNOW_LASTS + HintRow.SNOW_RESTS * 2)
	is_equal(Learned._times["snowball"], 1, "nothing counts that fingers don't see")
	ui.set_device(&"keys")
	UiState.the.change({ &"snowball": &"" })
	_start_anew(false)
	ui.set_device(&"pad")
	is_equal(HintRow.words(&"up")[1], "Get up", "with a controller")
	ui.set_device(&"touch")
	is_equal(HintRow.words(&"up")[1], "Walk to get up", "and for fingers")
	ui.set_device(&"keys")
	Learned.master(&"throw")

func _everywhere() -> void:
	# The world has it otherwise
	var slot := AboveWorld.offer_slot
	root.add_child(slot)
	slot.show()
	var button := ui.hud._offer
	for i in Learned.ENOUGH + 1:
		UiState.the.change({ &"offer": { kind = &"cast" } })
		await _settle()
		is_true(button.get_child_count() > 0 and not button.find_children("*", "UiButton", true, false).is_empty(), "where to fish, time %d" % (i + 1))
		is_equal(not button._moment.is_stopped(), i == Learned.ENOUGH, "for a moment only once they have done it often: time %d" % (i + 1))
		OfferButton.take(func() -> void: pass)
		if i == Learned.ENOUGH: break
		slot.hide()
		UiState.the.change({ &"offer": {} })
		await _settle()
		slot.show()
	# Somewhere else and back, out of sight in between
	slot.hide()
	UiState.the.change({ &"offer": {} })
	button._moment.stop()
	UiState.the.change({ &"offer": { kind = &"cast" } })
	slot.show()
	is_true(not button._moment.is_stopped(), "for a moment again the next time")
	button._moment.timeout.emit()
	await _settle()
	is_true(button.find_children("*", "UiButton", true, false).is_empty(), "gone, while it can still be done")
	ui.set_device(&"touch")
	await _settle()
	is_true(not button.find_children("*", "UiButton", true, false).is_empty(), "fingers always have it")
	ui.set_device(&"keys")
	UiState.the.change({ &"offer": { kind = &"kindle" } })
	await _settle()
	is_true(button._moment.is_stopped(), "a fire says so every time")
	ui.show_page(&"character")
	await _settle()
	is_true(not button.is_visible_in_tree(), "not beside their own face on the Character page")
	ui.menu.close()
	await _settle()
	is_true(button.is_visible_in_tree(), "there again after that")
	root.remove_child(slot)

func _keeps_it() -> void:
	Learned.forget_all()
	is_true(Learned.knows(&"cast") and Learned.knows(&"throw"), "still known the next time")
	Learned.begin(true)
	is_true(not Learned.is_new(), "nobody is new twice")
	# Whoever has thrown one before there was this list
	_start_anew(false)
	FileAccess.open(Learned.THREW, FileAccess.WRITE).close()
	Learned.forget_all()
	is_true(Learned.knows(&"throw"), "what was known before")
