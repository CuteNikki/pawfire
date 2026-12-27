class_name NameTag
extends Control
# What floats above someone's head: their name, their microphone, and what they say (labels.ts, bubbles.ts, microphone.ts). It's
# drawn anew only when it changes. Its place is the middle of its lower edge.

# How many messages of someone there are at once. The oldest makes room for a new one.
const MOST := 4
# How long a message stays, in seconds: enough to notice it, and to read that many letters a second
const SHOWN_LEAST := 6.0
const NOTICE := 2.0
const LETTERS := 15.0
const WIDEST := 240.0
const GAP := 4.0
const TEXT := 14
const LINES := 4
const NAME_PAD := Vector2(10, 2)
const BUBBLE_PAD := Vector2(16, 6)
const CORNER := 10
const ICON := 14.0
# The microphone, beside a name and without one
const METER := 24.0
const METER_ALONE := 32.0
# The part of its icon that fills up, on 24 pixels
const FULL := Rect2(9, 2, 6, 13)
const ICONS := { &"whisper": &"lock", &"warning": &"triangle-alert" }
const COLORS := { &"usual": [&"card", &"card-foreground"], &"whisper": [&"whisper", &"card-foreground"], &"warning": [&"destructive-fill", &"white"] }

class Bubble:
	var words: TextParagraph
	var size: Vector2
	var kind: StringName
	# How long it still stays, in seconds
	var left: float

var called := ""
# How much of the name there is to see, from 0 to 1
var name_shown := 1.0:
	set(to):
		if name_shown == to: return
		name_shown = to
		queue_redraw()
# Without a name, there's still what they say and whether they talk
var is_nameless := false:
	set(on):
		if is_nameless == on: return
		is_nameless = on
		queue_redraw()
# Something to click on that is there instead of the name
var slot: Control = null:
	set(to):
		if slot == to: return
		slot = to
		queue_redraw()
# How loud they are, from 0 to 1, or below 0 without a microphone that is on
var level := -1.0
var is_silenced := false

var _said: Array[Bubble] = []
var _remark: Bubble = null
var _name_line := TextLine.new()
var _name_size := Vector2.ZERO

func _init(its_name := "") -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	called = its_name
	Settings.the.changed.connect(_follow_setting)

func _follow_setting(name: StringName) -> void:
	if name != &"text_size" and name != &"theme": return
	_name_size = Vector2.ZERO
	queue_redraw()

static func text_size() -> int: return roundi(TEXT * Ui.text_scale)
static func widest() -> float: return WIDEST * Ui.text_scale

# Long ones stay longer, in seconds
static func reading_time(text: String) -> float: return maxf(SHOWN_LEAST, NOTICE + text.length() / LETTERS)

func has_bubbles() -> bool: return not _said.is_empty() or _remark != null

# `parts` are { text, mention }, as Mentions has them
func say(parts: Array, seconds: float, is_whisper: bool) -> void:
	if _said.size() == MOST: _said.pop_front()
	_said.append(_bubble(parts, seconds, &"whisper" if is_whisper else &"usual"))
	queue_redraw()

# Something short about what they do, such as what they caught. There's only one, so the next takes its place.
func tell(text: String, seconds: float, kind := &"usual") -> void:
	_remark = _bubble([{ text = text, mention = false }], seconds, kind)
	queue_redraw()

# Takes the remark away. What was said stays.
func hush() -> void:
	if _remark == null: return
	_remark = null
	queue_redraw()

func show_voice(loud: float, silenced := false) -> void:
	# In so many steps that nobody sees them
	loud = snappedf(loud, 0.05) if loud >= 0.0 else -1.0
	if level == loud and is_silenced == silenced: return
	level = loud
	is_silenced = silenced
	queue_redraw()

func update(seconds: float) -> void:
	if _remark != null:
		_remark.left -= seconds
		if _remark.left <= 0: hush()
	if not _said: return
	var count := _said.size()
	for bubble in _said: bubble.left -= seconds
	_said = _said.filter(func(bubble: Bubble) -> bool: return bubble.left > 0)
	if _said.size() != count: queue_redraw()

func _bubble(parts: Array, seconds: float, kind: StringName) -> Bubble:
	var bubble := Bubble.new()
	var words := TextParagraph.new()
	words.alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.max_lines_visible = LINES
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	if kind in ICONS: words.add_object(kind, Vector2(ICON, ICON) * Ui.text_scale + Vector2(GAP, 0), INLINE_ALIGNMENT_CENTER)
	for part: Dictionary in parts: words.add_string(part.text, UiFonts.of(&"sans", 800 if part.mention else 600), text_size())
	var most := widest() - BUBBLE_PAD.x * 2
	words.width = most
	# As wide as its longest line, which the others are in the middle of
	words.width = minf(ceilf(words.get_size().x) + 1.0, most)
	bubble.words = words
	bubble.size = Vector2(words.width, words.get_size().y) + BUBBLE_PAD * 2
	bubble.kind = kind
	bubble.left = seconds
	return bubble

func _shape_name() -> void:
	_name_line.clear()
	_name_line.add_string(called, UiFonts.of(&"sans", 700), text_size())
	_name_line.width = -1
	_name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if _name_line.get_size().x > widest() - NAME_PAD.x * 2: _name_line.width = widest() - NAME_PAD.x * 2
	_name_size = _name_line.get_size().ceil() + NAME_PAD * 2

static func _box(color: Color, corner: int, has_shadow: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	if has_shadow:
		box.shadow_color = Color(0, 0, 0, 0.16 * color.a)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0, 2)
	return box

func _draw() -> void:
	var bottom := 0.0
	if slot:
		bottom -= slot.get_combined_minimum_size().y if slot.get_child_count() == 0 else (slot.get_child(0) as Control).size.y
		if level >= 0: _draw_meter(Vector2((slot.get_child(0) as Control).size.x / 2.0 + GAP + METER / 2.0 if slot.get_child_count() else 0.0, bottom / 2.0), METER)
	elif called and not is_nameless:
		if not _name_size: _shape_name()
		if name_shown > 0:
			var at := Vector2(-_name_size.x / 2.0, -_name_size.y).round()
			draw_style_box(_box(Ui.color(&"tag", 0.75 * name_shown), roundi(_name_size.y / 2.0), false), Rect2(at, _name_size))
			_name_line.draw(get_canvas_item(), at + NAME_PAD, Ui.color(&"tag-foreground", name_shown))
			if level >= 0: _draw_meter(Vector2(_name_size.x / 2.0 + GAP + METER / 2.0, -METER / 2.0), METER)
		bottom -= _name_size.y
	elif level >= 0:
		_draw_meter(Vector2(0, -METER_ALONE / 2.0), METER_ALONE)
		bottom -= METER_ALONE
	if _remark != null: bottom = _draw_bubble(_remark, bottom)
	for i in range(_said.size() - 1, -1, -1): bottom = _draw_bubble(_said[i], bottom)

func _draw_bubble(bubble: Bubble, bottom: float) -> float:
	var at := Vector2(-bubble.size.x / 2.0, bottom - GAP - bubble.size.y).round()
	var colors: Array = COLORS[bubble.kind]
	draw_style_box(_box(Ui.color(colors[0]), roundi(bubble.size.y / 2.0) if bubble.kind == &"warning" else CORNER, true), Rect2(at, bubble.size))
	bubble.words.draw(get_canvas_item(), at + BUBBLE_PAD, Ui.color(colors[1]))
	if bubble.kind in ICONS:
		# In the middle of the first line
		var side := ICON * Ui.text_scale
		var spot := Vector2(bubble.words.get_line_object_rect(0, bubble.kind).position.x, (bubble.words.get_line_size(0).y - side) / 2.0)
		draw_texture_rect(UiIcon.of(ICONS[bubble.kind]), Rect2(at + BUBBLE_PAD + spot, Vector2.ONE * side), false, Ui.color(&"whisper-foreground" if bubble.kind == &"whisper" else &"white"))
	return at.y

func _draw_meter(middle: Vector2, wide: float) -> void:
	draw_circle(middle, wide / 2.0, Ui.color(&"tag", 0.75), true, -1.0, true)
	var side := wide * (2.0 / 3.0)
	var at := middle - Vector2.ONE * side / 2.0
	var scale_by := side / 24.0
	if level > 0:
		# From below, as far as they are loud
		var high := FULL.size.y * level
		var part := Rect2(at + (FULL.position + Vector2(0, FULL.size.y - high)) * scale_by, Vector2(FULL.size.x, high) * scale_by)
		draw_style_box(_box(Ui.color(&"ring"), roundi(part.size.x / 2.0), false), part)
	var ink := Ui.color(&"tag-foreground")
	draw_texture_rect(UiIcon.of(&"mic"), Rect2(at, Vector2.ONE * side), false, ink)
	if is_silenced:
		draw_line(at + Vector2(3, 3) * scale_by, at + Vector2(21, 21) * scale_by, Ui.color(&"tag"), 6 * scale_by, true)
		draw_line(at + Vector2(3, 3) * scale_by, at + Vector2(21, 21) * scale_by, ink, 2 * scale_by, true)
