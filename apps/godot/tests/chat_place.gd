extends "res://tests/checks.gd"
# The chat is in front of nothing that there is to press or to read, on small screens as well

const HAZEL := "Hazel the Great"

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	# One of them invites the player, which would be in the way of what's looked at here
	UiState.the.change({ &"friends": {} })
	DirAccess.remove_absolute(Learned.FILE)
	Learned.forget_all()
	Learned.begin(true)
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {}, &"offer": {}, &"snowball": &"" })
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(390, 844)]:
		await _start(wide, &"touch")
		await _invitation(wide)
		await _layers(wide)
		ui.queue_free()
		await process_frame
	await _turned()
	await _row()
	await _asks_to_leave()
	await _through()
	for wide: Vector2i in [Vector2i(375, 667), Vector2i(800, 600), Vector2i(1280, 720)]:
		await _start(wide, &"keys")
		await _hint(wide)
		ui.queue_free()
		await process_frame
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(844, 390), Vector2i(1280, 720)]:
		for device: StringName in [&"keys", &"touch"]:
			await _start(wide, device)
			await _points(wide, device)
			ui.queue_free()
			await process_frame

# The wheel stays on the screen as a whole when a phone is turned while it's open
func _turned() -> void:
	await _start(Vector2i(390, 844), &"touch")
	ui.hud.open_wheel(&"emotes")
	root.size = Vector2i(844, 390)
	await _settle()
	var wheel := ui.hud.wheel()
	is_true(Rect2(0, 0, 844, 390).encloses(Rect2(wheel._center, Vector2.ZERO).grow(Wheel.RIM)), "the wheel on a phone that is turned: %s" % wheel._center)
	wheel.close()
	await _settle()
	is_true(not AboveWorld.wheel, "nothing is in the way of words anymore")
	ui.queue_free()
	await process_frame

# The buttons at the top are neither in front of a page nor of a wheel, nor do they look out from behind one
func _row() -> void:
	const SMALL: Array[Vector2i] = [Vector2i(568, 320), Vector2i(640, 360), Vector2i(844, 390), Vector2i(932, 430)]
	for screen: Array in SMALL.map(func(wide: Vector2i) -> Array: return [wide, &"touch"]) + [[Vector2i(390, 844), &"touch"], [Vector2i(844, 390), &"keys"]]:
		await _start(screen[0], screen[1])
		var row: HudButton = ui.hud._players_button
		for page: StringName in [&"list", &"character", &"camp", &"catches", &"settings", &"map"]:
			ui.show_page(page)
			await _settle()
			is_true(not row.is_visible_in_tree(), "%s: the buttons are gone behind %s" % [screen, page])
		ui.menu.close()
		await _settle()
		is_true(row.is_visible_in_tree(), "%s: and there again after that" % [screen])
		ui.hud.open_wheel(&"emotes")
		await _settle()
		is_true(not row.is_visible_in_tree() or _rect(row).end.y < ui.hud.wheel()._center.y - Wheel.RIM, "%s: no wheel touches them" % [screen])
		ui.hud.wheel().close()
		await _settle()
		is_true(row.is_visible_in_tree(), "%s: nor are they gone after one" % [screen])
		ui.queue_free()
		await process_frame

# Only while there's something to lose
func _asks_to_leave() -> void:
	await _start(Vector2i(1280, 720), &"keys")
	for phase: Array in [[&"menu", false], [&"joining", false], [&"playing", true], [&"reconnecting", false], [&"playing", true]]:
		UiState.the.change({ &"phase": phase[0] })
		is_equal(BrowserPage.asks, phase[1], "%s: the browser asks before the page is left" % phase[0])
	ui.queue_free()
	await process_frame

# Hears of fingers as the world does, after the interface
class Below extends Node:
	var count := 0
	func _unhandled_input(event: InputEvent) -> void: if event is InputEventScreenTouch and event.pressed: count += 1

# What's only there to read leaves its fingers to the world, where they walk
func _through() -> void:
	await _start(Vector2i(390, 844), &"touch")
	_step_hints()
	await _settle()
	_lets_through("Hint", "a hint")
	UiState.the.change({ &"ghost": { hidden = true, flying = true } })
	await _settle()
	_lets_through("Sign", "that nobody sees them")
	UiState.the.change({ &"ghost": { hidden = false, flying = false }, &"phase": &"reconnecting" })
	await _settle()
	_lets_through("Sign", "that the connection is gone")
	UiState.the.change({ &"phase": &"playing" })
	ui.queue_free()
	await process_frame

func _lets_through(type: String, what: String) -> void:
	var signs := ui.find_children("*", "PanelContainer", true, false).filter(func(one: Control) -> bool: return one.theme_type_variation == type and one.is_visible_in_tree())
	is_true(not signs.is_empty(), "%s is there" % what)
	var below := Below.new()
	root.add_child(below)
	for one: Control in signs:
		for is_down: bool in [true, false]:
			var event := InputEventScreenTouch.new()
			event.position = _rect(one).get_center()
			event.pressed = is_down
			Input.parse_input_event(event)
		Input.flush_buffered_events()
	is_equal(below.count, signs.size(), "%s: a finger there is for the world" % what)
	below.free()

func _start(wide: Vector2i, device: StringName) -> void:
	root.min_size = Vector2i(200, 200)
	root.size = wide
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	ui = GameUi.new()
	root.add_child(ui)
	ui.set_device(device)
	await _settle()
	is_equal(Vector2i(Ui.size), wide, "that small")

func _invitation(wide: Vector2i) -> void:
	UiState.the.change({
		&"party_invites": [{ id = "a", name = HAZEL, look = UiExample.fox }],
		&"chat": [game.say_line(1, HAZEL, "", "invites you to their party")],
	})
	await _settle()
	var pill := _rect(ui.hud._party_offer.find_children("*", "UiButton", true, false)[0])
	is_true(Rect2(Vector2.ZERO, wide).encloses(pill), "%d: the invitation is on the screen" % wide.x)
	_is_free(pill, "%d: the invitation" % wide.x)
	# Up again once it's gone
	var before: float = _lines()[0].position.y
	UiState.the.change({ &"party_invites": [] })
	await _settle()
	is_true(_lines()[0].position.y < before, "%d: the chat takes its place again" % wide.x)

# A friend's name and hug can be anywhere. What's said is behind them, but for the chat that's open.
func _layers(wide: Vector2i) -> void:
	is_true(_is_behind(ui.chat, AboveWorld.prompts) and _is_behind(ui.top_left, ui.chat), "%d: the closed chat is behind what there is to press in the world" % wide.x)
	ui.chat.open()
	await _settle()
	is_true(_is_behind(ui.hud, ui.chat) and _is_behind(ui.chat, ui.menu), "%d: the open one is in front of it, and behind the menu" % wide.x)
	ui.chat.close()
	await _settle()
	is_true(_is_behind(ui.chat, AboveWorld.prompts), "%d: and goes back" % wide.x)
	UiState.the.change({ &"phase": &"menu" })
	await _settle()
	is_true(_is_behind(ui.menu, ui.chat) and _is_behind(ui.chat, ui._chat_button), "%d: in front of the menu that the game opens with" % wide.x)
	UiState.the.change({ &"phase": &"playing" })
	await _settle()
	is_true(_is_behind(ui.chat, AboveWorld.prompts), "%d: and behind again in the camp" % wide.x)

# What there is to press where something is, such as water to fish in, goes around what's said, wherever on the screen or past its
# edge that is
func _points(wide: Vector2i, device: StringName) -> void:
	const STEPS := 9
	const PAST := 100.0
	const AWAY := 6.0
	UiState.the.change({ &"offer": { kind = &"cast" }, &"chat": [game.say_line(1, HAZEL, "", "one two"), game.say_line(2, "Birch", "", "three four five six")] })
	var above := AboveWorld.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	root.add_child(above)
	var slot := AboveWorld.offer_slot
	above.place_beside(slot, Vector3(0, 0, -AWAY), 0.3)
	above.update(camera)
	await _settle()
	var button: Control = slot.get_child(0)
	is_true(button.size.x > 40, "%s, %s: something to press" % [wide, device])
	for is_open: bool in [false, true]:
		if is_open: ui.chat.open()
		await _settle()
		var said := ui.chat.covers()
		is_true(said.has_area() and Rect2(Vector2.ZERO, wide).encloses(said), "%s, %s: where the chat is: %s" % [wide, device, said])
		var hidden := []
		for i in STEPS * STEPS:
			var share := Vector2(i % STEPS, i / STEPS) / (STEPS - 1)
			above.hide_label(slot)
			above.place_beside(slot, camera.project_position(share * (Vector2(wide) + Vector2(PAST, PAST) * 2) - Vector2(PAST, PAST), AWAY), 0.3)
			above.update(camera)
			var pill := Rect2(slot.position - Vector2(button.size.x / 2, button.size.y), button.size)
			if pill.grow(-1).intersects(said) or not Rect2(Vector2.ZERO, wide).encloses(pill): hidden.append([share, pill])
		is_true(hidden.is_empty(), "%s, %s, %s: what to press is on the screen, beside the chat: not %s" % [wide, device, "open" if is_open else "closed", hidden.slice(0, 4)])
	ui.chat.close()
	above.hide_label(slot)
	above.queue_free()
	camera.queue_free()
	UiState.the.change({ &"offer": {} })
	await _settle()

static func _is_behind(one: Control, other: Control) -> bool: return one.get_index() < other.get_index()

func _hint(wide: Vector2i) -> void:
	UiState.the.change({ &"chat": [game.say_line(1, HAZEL, "", "one two"), game.say_line(2, HAZEL, "", "three four five six"), game.say_line(3, HAZEL, "", "seven, and so much more that it takes all the room that there is for it")] })
	var row := _step_hints()
	await _settle()
	var hints := row.find_children("*", "PanelContainer", true, false)
	is_true(not hints.is_empty(), "%d: a hint" % wide.x)
	if hints: _is_free(_rect(hints[0]), "%d: the hint" % wide.x)

func _step_hints() -> HintRow:
	DirAccess.remove_absolute(Learned.FILE)
	Learned.forget_all()
	Learned.begin(true)
	var row: HintRow = ui.hud.find_children("*", "HintRow", true, false)[0]
	for i in 12: row.step(HintRow.TICK)
	return row

func _lines() -> Array: return ui.chat.find_children("*", "RichTextLabel", true, false).map(_rect)
static func _rect(one: Control) -> Rect2: return one.get_global_rect()

func _is_free(rect: Rect2, what: String) -> void:
	var lines := _lines()
	is_true(not lines.is_empty(), "%s: there's something in the chat" % what)
	for line: Rect2 in lines: is_true(not line.intersects(rect), "%s isn't covered: %s, %s" % [what, line, rect])

func _settle() -> void: for i in 8: await process_frame
