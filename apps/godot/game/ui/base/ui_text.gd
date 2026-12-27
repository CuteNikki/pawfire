class_name UiText
extends UiBox
# Text, broken into lines as wide as there's room. Some of it can look different: `parts` are strings, or dictionaries with
# `text`, `color` (a name), `weight`, `is_underlined`, or `icon` and `size` for a little picture in the line.

const WRAPPED := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
const ANYWHERE := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
const NO_LIMIT := -1.0

var text := "":
	set(next):
		if next == text and parts.is_empty(): return
		text = next
		parts = []
		_change_text()
var parts: Array = []:
	set(next):
		if next == parts: return
		parts = next
		_change_text()

var _lines := TextParagraph.new()
var _set_for := NAN

func _is_text() -> bool: return true

func _change_text() -> void:
	_set_for = NAN
	mark_dirty()
	queue_redraw()

func _text_changed() -> void: _set_for = NAN

func _of(part: Variant) -> UiInk:
	if part is String or not part.get("weight"): return ink
	var other := UiInk.new()
	other.family = ink.family
	other.weight = part.weight
	other.is_tabular = ink.is_tabular
	return other

# Breaks it into lines for a width
func _set_lines(width: float) -> void:
	if width == _set_for: return
	_set_for = width
	_lines.clear()
	var cuts := style.cuts
	var is_cut := cuts > 0 and width > 0
	_lines.break_flags = TextServer.BREAK_MANDATORY if ink.is_one_line else ANYWHERE if width > 1 else WRAPPED
	_lines.width = width + ROUNDING if width > 0 and (is_cut or not ink.is_one_line) else NO_LIMIT
	_lines.max_lines_visible = cuts if is_cut else -1
	_lines.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if is_cut else TextServer.OVERRUN_NO_TRIMMING
	_lines.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lines.justification_flags = TextServer.JUSTIFICATION_NONE
	if parts:
		for i in parts.size():
			var part: Variant = parts[i]
			if part is Dictionary and part.has("icon"):
				var side: float = part.get("size", ink.size)
				_lines.add_object(i, Vector2(side + part.get("gap", 0.0), side), INLINE_ALIGNMENT_CENTER)
			else: _lines.add_string(part if part is String else part.text, _of(part).font(), roundi(ink.size), "", i)
	else: _lines.add_string(text, ink.font(), roundi(ink.size))

func _content_wide(which: int) -> float:
	if text == "" and parts.is_empty(): return 0
	if which == LEAST and ink.breaks_anywhere and not ink.is_one_line: return ink.size
	_set_lines(1.0 if which == LEAST and not ink.is_one_line else NO_LIMIT)
	var width := 0.0
	for i in _lines.get_line_count(): width = maxf(width, _lines.get_line_width(i))
	return ceilf(width * 64) / 64

func _count_lines(width: float) -> int:
	_set_lines(maxf(width, 2))
	var count := _lines.get_line_count()
	return mini(count, style.cuts) if style.cuts else count

func _content_tall(width: float) -> float:
	if text == "" and parts.is_empty(): return 0
	return _count_lines(width) * ink.line

# As Chrome has it, with whole pixels above and below
func baseline(_width: float) -> float:
	var heights: Vector2 = UiFonts.HEIGHTS[ink.family] * ink.size
	var ascent := roundf(heights.x)
	return style.pad_top + style.line_top + floorf((ink.line - ascent - roundf(heights.y)) / 2) + ascent

# How wide its longest line is, once it's laid out
func longest() -> float:
	_set_lines(maxf(size.x - _across(), 2))
	var width := 0.0
	for i in _lines.get_line_count(): width = maxf(width, _lines.get_line_width(i))
	return width

func _draw_inside() -> void:
	if text == "" and parts.is_empty(): return
	var width := size.x - _across()
	var count := _count_lines(width)
	if ink.is_balanced and count > 1: width = _balanced(width, count)
	var top := (1.0 if is_divided else 0.0) + baseline(0)
	var canvas := get_canvas_item()
	var server := TextServerManager.get_primary_interface()
	for i in count:
		var own := _lines.get_line_width(i)
		var room := size.x - _across() - own
		var x := style.pad_left + style.line_left
		if ink.align == HORIZONTAL_ALIGNMENT_CENTER: x += room / 2
		elif ink.align == HORIZONTAL_ALIGNMENT_RIGHT: x += room
		var at := Vector2(maxf(x, style.pad_left + style.line_left), roundf((top + i * ink.line) * Ui.density) / Ui.density)
		var line := _lines.get_line_rid(i)
		if parts: _draw_parts(line, at)
		else: server.shaped_text_draw(line, canvas, at, -1, -1, ink.color)
		if style.is_underlined: draw_rect(Rect2(at.x, at.y + 2, own, 1), ink.color)

# The narrowest that takes as many lines
func _balanced(width: float, count: int) -> float:
	var low := width / 2
	var high := width
	for tries in 7:
		var middle := (low + high) / 2
		if _count_lines(middle) > count: low = middle
		else: high = middle
	_count_lines(high)
	return high

func _draw_parts(line: RID, at: Vector2) -> void:
	var canvas := get_canvas_item()
	var server := TextServerManager.get_primary_interface()
	var ends := PackedInt32Array()
	var end := 0
	for part: Variant in parts:
		end += 1 if part is Dictionary and part.has("icon") else (part if part is String else part.text as String).length()
		ends.append(end)
	var x := at.x
	var x_height := ink.size * 0.35
	for glyph: Dictionary in server.shaped_text_get_glyphs(line):
		var n := 0
		while n < ends.size() - 1 and glyph.start >= ends[n]: n += 1
		var part: Variant = parts[n]
		var color := ink.color
		if part is Dictionary and part.has("color"): color = Ui.color(part.color, part.get("alpha", 1.0))
		if part is Dictionary and part.has("icon"):
			var side: float = part.get("size", ink.size)
			var picture := UiIcon.texture(part.icon, side, part.get("stroke", 2.0))
			draw_texture_rect(picture, Rect2(x, roundf(at.y - x_height - side / 2), side, side), false, color)
		else:
			for again in glyph.repeat:
				if glyph.font_rid.is_valid(): server.font_draw_glyph(glyph.font_rid, canvas, glyph.font_size, Vector2(x + glyph.advance * again, at.y) + glyph.offset, glyph.index, color)
			if part is Dictionary and part.get("is_underlined", false): draw_rect(Rect2(x, at.y + 2, glyph.advance, 1), color)
		x += glyph.advance * glyph.repeat
