extends "res://tests/checks.gd"
# The chat is in front of nothing that there is to press or to read, on small screens as well

const HAZEL := "Hazel the Great"

var ui: GameUi
var game := UiExample.new()

func run() -> void:
	Ui.game = game
	game.fill("signed-in", "playing")
	Learned.forget_all()
	Learned.begin(true)
	UiState.the.change({ &"party": {}, &"party_invites": [], &"neighbor": {}, &"offer": {}, &"snowball": &"" })
	for wide: Vector2i in [Vector2i(320, 568), Vector2i(390, 844)]:
		await _start(wide, &"touch")
		await _invitation(wide)
		ui.queue_free()
		await process_frame
	for wide: Vector2i in [Vector2i(375, 667), Vector2i(800, 600), Vector2i(1280, 720)]:
		await _start(wide, &"keys")
		await _hint(wide)
		ui.queue_free()
		await process_frame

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

func _hint(wide: Vector2i) -> void:
	UiState.the.change({ &"chat": [game.say_line(1, HAZEL, "", "one two"), game.say_line(2, HAZEL, "", "three four five six"), game.say_line(3, HAZEL, "", "seven, and so much more that it takes all the room that there is for it")] })
	Learned.forget_all()
	Learned.begin(true)
	var row: HintRow = ui.hud.find_children("*", "HintRow", true, false)[0]
	for i in 12: row.step(HintRow.TICK)
	await _settle()
	var hints := row.find_children("*", "PanelContainer", true, false)
	is_true(not hints.is_empty(), "%d: a hint" % wide.x)
	if hints: _is_free(_rect(hints[0]), "%d: the hint" % wide.x)

func _lines() -> Array: return ui.chat.find_children("*", "RichTextLabel", true, false).map(_rect)
static func _rect(one: Control) -> Rect2: return one.get_global_rect()

func _is_free(rect: Rect2, what: String) -> void:
	var lines := _lines()
	is_true(not lines.is_empty(), "%s: there's something in the chat" % what)
	for line: Rect2 in lines: is_true(not line.intersects(rect), "%s isn't covered: %s, %s" % [what, line, rect])

func _settle() -> void: for i in 8: await process_frame
