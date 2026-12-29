class_name UiLetters
extends Node
# Has pictures of all usual letters made ahead of time, a few in every frame. Godot makes them once they are first drawn, and then
# sends all of the picture they are on to the graphics card again for each one: a new page did that a hundred times in one frame,
# with half a megabyte each.

# A few at once, which takes less than a millisecond on a phone
const AT_ONCE := 6
const LETTERS := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:;!?'\"()/%+-@#&°_*="
# The fonts there are on pages, as family, weight and size, those there's most of first. The last ones are as large as the player wants.
const USED: Array[Array] = [
	[&"sans", 700, UiTheme.TEXT], [&"sans", 400, UiTheme.TEXT], [&"sans", 700, UiTheme.TEXT_LARGE], [&"display", 400, UiTheme.TITLE],
	[&"sans", 600, UiTheme.TEXT], [&"sans", 700, UiTheme.TEXT_SMALL], [&"sans", 400, UiTheme.TEXT_SMALL], [&"sans", 600, UiTheme.TEXT_SMALL],
	[&"sans", 500, UiTheme.TEXT], [&"display", 700, UiTheme.TITLE_SMALL],
]
const SCALED: Array[Array] = [[&"sans", 700, UiTheme.TEXT], [&"sans", 600, UiTheme.TEXT], [&"sans", 800, UiTheme.TEXT], [&"sans", 600, UiTheme.TEXT_SMALL]]

# What's still to be made: { font, size, at: the first letter }
var _left: Array[Dictionary] = []
# How many pixels wide what they are for is on the screen, and how large the player wants what others say
var _made_for := Vector2.ZERO

func _ready() -> void:
	Ui.root.changed.connect(_begin)
	_begin()

func _begin() -> void:
	var wanted := Vector2(Ui.density, Ui.text_scale)
	if _made_for == wanted: return
	_made_for = wanted
	_left.clear()
	# There's no asking for those in between, which only some Androids need
	if not is_equal_approx(Ui.density, roundf(Ui.density)): return
	var known := {}
	var add := func(family: StringName, weight: int, size: int) -> void:
		var key := [family, weight, size]
		if known.has(key): return
		known[key] = true
		for at in range(0, LETTERS.length(), AT_ONCE): _left.append({ font = UiFonts.of(family, weight), size = size, at = at })
	for one in USED: add.callv(one)
	for one in SCALED: add.call(one[0], one[1], roundi(one[2] * Ui.text_scale))
	set_process(true)

func _process(_seconds: float) -> void:
	if not _left:
		set_process(false)
		return
	var next: Dictionary = _left.pop_front()
	# With these it finds out which pictures they need, and how wide they are
	var line := TextLine.new()
	line.add_string(LETTERS.substr(next.at, AT_ONCE), next.font, next.size)
	var server := TextServerManager.get_primary_interface()
	var fine := Vector2i(roundi(next.size * Ui.density), 0)
	for letter: Dictionary in server.shaped_text_get_glyphs(line.get_rid()): if letter.font_rid.is_valid(): server.font_render_glyph(letter.font_rid, fine, letter.index)
