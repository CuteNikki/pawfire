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
# What comes after the name of whoever is away, and how much of it there is to see
const AWAY := "away"
const AWAY_PALE := 0.75
const AWAY_GAP := 6.0
const BUBBLE_PAD := Vector2(16, 6)
const CORNER := 10
const ICON := 14.0
# The microphone, beside a name and without one
const METER := 24.0
const METER_ALONE := 32.0
# The bar with how much longer someone can swim: how large it is, with an edge around what's left, and in how many steps it shrinks
const STRENGTH := Vector2(72, 12)
const STRENGTH_EDGE := 3.0
const STRENGTH_STEPS := 66.0
# The part of its icon that fills up, on 24 pixels
const FULL := Rect2(9, 2, 6, 13)
# The three dots while they write something, that go up one after the other: how big they are, how far they rise, and in seconds
# how long a round takes, how much of it they move for, and how much later the next one is
const DOTS := 3
const DOT := 6.0
const DOTS_HIGH := 32.0
const DOTS_PAD := 12.0
const DOT_RISE := 3.2
const DOT_PALE := 0.4
const DOT_ROUND := 1.2
const DOT_MOVES := 0.72
const DOT_LATER := 0.16
const ICONS := { &"whisper": &"lock", &"warning": &"triangle-alert" }
const COLORS := { &"usual": [&"card", &"card-foreground"], &"whisper": [&"whisper", &"card-foreground"], &"warning": [&"destructive-fill", &"white"], &"action": [&"card", &"muted-foreground"] }

class Bubble:
	var text := ""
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
# Whether the player is about to pick them from a list, so it's there however far away they are
var is_pointed_out := false:
	set(on):
		if is_pointed_out == on: return
		is_pointed_out = on
		queue_redraw()
# Something to click on that is there instead of the name
var slot: Control = null:
	set(to):
		if slot == to: return
		slot = to
		queue_redraw()
# Whether they said that they are away for a while
var is_afk := false:
	set(on):
		if is_afk == on: return
		is_afk = on
		_name_size = Vector2.ZERO
		queue_redraw()
# How loud they are, from 0 to 1, or below 0 without a microphone that is on
var level := -1.0
var is_silenced := false
# How much longer someone can swim, from 1 to 0, or below 0 for those who don't
var strength := -1.0:
	set(value):
		# In so many steps that nobody sees them
		value = ceilf(value * STRENGTH_STEPS) / STRENGTH_STEPS if value >= 0.0 else -1.0
		if strength == value: return
		strength = value
		queue_redraw()
# Whether they are writing something, which is where the next message will be
var is_typing := false:
	set(on):
		if is_typing == on: return
		is_typing = on
		_typed_for = 0.0
		queue_redraw()

# All it takes up, from its place: as wide as the widest part, and as high as all of them
var box := Rect2()

var _said: Array[Bubble] = []
var _remark: Bubble = null
var _action: Bubble = null
var _typed_for := 0.0
var _name_line := TextLine.new()
var _away_line := TextLine.new()
var _name_size := Vector2.ZERO
# How large what's in the slot was when all of this was drawn
var _slot_size := Vector2.ZERO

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

func has_bubbles() -> bool: return not _said.is_empty() or _remark != null or _action != null or is_typing

# `parts` are { text, mention }, as Mentions has them
func say(parts: Array, seconds: float, kind := &"usual") -> void:
	if _said.size() == MOST: _said.pop_front()
	_said.append(_bubble(parts, seconds, kind))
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

func remark() -> String: return _remark.text if _remark else ""

# The same, but only if it's still this one
func take_back(text: String) -> void: if _remark and remark() == text: hush()

# What they do right now, in words such as "waves", or nothing for an empty text
func act(text: String, seconds := 0.0) -> void:
	if not text and _action == null: return
	_action = _bubble([{ text = text, mention = false }], seconds, &"action") if text else null
	queue_redraw()

func show_voice(loud: float, silenced := false) -> void:
	# In so many steps that nobody sees them
	loud = snappedf(loud, 0.05) if loud >= 0.0 else -1.0
	if level == loud and is_silenced == silenced: return
	level = loud
	is_silenced = silenced
	queue_redraw()

func update(seconds: float) -> void:
	if is_typing and not Ui.is_calm:
		_typed_for += seconds
		if is_visible_in_tree(): _move_dots()
	if _remark != null:
		_remark.left -= seconds
		if _remark.left <= 0: hush()
	if _action != null:
		_action.left -= seconds
		if _action.left <= 0: act("")
	if not _said: return
	var count := _said.size()
	for bubble in _said: bubble.left -= seconds
	_said = _said.filter(func(bubble: Bubble) -> bool: return bubble.left > 0)
	if _said.size() != count: queue_redraw()

func _bubble(parts: Array, seconds: float, kind: StringName) -> Bubble:
	var bubble := Bubble.new()
	bubble.text = "".join(parts.map(func(part: Dictionary) -> String: return part.text))
	var words := TextParagraph.new()
	words.alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.max_lines_visible = LINES
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_TRIM_END_EDGE_SPACES
	if kind in ICONS: words.add_object(kind, Vector2(ICON, ICON) * Ui.text_scale + Vector2(GAP, 0), INLINE_ALIGNMENT_CENTER)
	for part: Dictionary in parts: words.add_string(part.text, UiFonts.of(&"sans", 800 if part.mention else 600, false, kind == &"action"), text_size())
	var most := widest() - BUBBLE_PAD.x * 2
	var lines_at := func(wide: float) -> int:
		words.width = wide
		return words.get_line_count()
	words.width = EvenLines.narrowest(most, lines_at)
	# As wide as its longest line, which the others are in the middle of. The words keep their width, as they'd break elsewhere in less.
	bubble.words = words
	bubble.size = Vector2(minf(ceilf(words.get_size().x) + 1.0, words.width), words.get_size().y) + BUBBLE_PAD * 2
	bubble.kind = kind
	bubble.left = seconds
	return bubble

func _shape_name() -> void:
	_name_line.clear()
	_name_line.add_string(called, UiFonts.of(&"sans", 700), text_size())
	_name_line.width = -1
	_name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_away_line.clear()
	if is_afk: _away_line.add_string(AWAY, UiFonts.of(&"sans", 600), text_size())
	var room := _away_line.get_size().x + AWAY_GAP * Ui.text_scale if is_afk else 0.0
	var most := widest() - NAME_PAD.x * 2 - room
	if _name_line.get_size().x > most: _name_line.width = most
	_name_size = (_name_line.get_size() + Vector2(room, 0)).ceil() + NAME_PAD * 2

# The same few again and again, but for names that fade out
static var _boxes := {}
const MOST_BOXES := 64

static func _box(color: Color, corner: int, has_shadow: bool) -> StyleBoxFlat:
	var key := [color, corner, has_shadow]
	if _boxes.has(key): return _boxes[key]
	if _boxes.size() >= MOST_BOXES: _boxes.clear()
	var box := StyleBoxFlat.new()
	_boxes[key] = box
	box.bg_color = color
	box.set_corner_radius_all(corner)
	if has_shadow:
		box.shadow_color = Color(0, 0, 0, 0.16 * color.a)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0, 2)
	return box

func _draw() -> void:
	for dot in _dots: RenderingServer.canvas_item_set_visible(dot, is_typing)
	var bottom := 0.0
	box = Rect2()
	if slot:
		_slot_size = _size_of_slot()
		bottom -= _slot_size.y
		_takes(_slot_size.x, bottom)
		if level >= 0: _draw_meter(Vector2((slot.get_child(0) as Control).size.x / 2.0 + GAP + METER / 2.0 if slot.get_child_count() else 0.0, bottom / 2.0), METER)
	elif called and (not is_nameless or is_pointed_out):
		if not _name_size: _shape_name()
		var shown := 1.0 if is_pointed_out else name_shown
		if shown > 0:
			var ink := &"primary-foreground" if is_pointed_out else &"tag-foreground"
			var at := Vector2(-_name_size.x / 2.0, -_name_size.y).round()
			draw_style_box(_box(Ui.color(&"primary") if is_pointed_out else Ui.color(&"tag", 0.75 * shown), roundi(_name_size.y / 2.0), false), Rect2(at, _name_size))
			_name_line.draw(get_canvas_item(), at + NAME_PAD, Ui.color(ink, shown))
			if is_afk: _away_line.draw(get_canvas_item(), at + NAME_PAD + Vector2(_name_line.get_size().x + AWAY_GAP * Ui.text_scale, 0), Ui.color(ink, AWAY_PALE * shown))
			if level >= 0: _draw_meter(Vector2(_name_size.x / 2.0 + GAP + METER / 2.0, -METER / 2.0), METER)
		bottom -= _name_size.y
		_takes(_name_size.x, bottom)
	elif level >= 0:
		_draw_meter(Vector2(0, -METER_ALONE / 2.0), METER_ALONE)
		bottom -= METER_ALONE
	if strength >= 0: bottom = _draw_strength(bottom)
	if _action != null: bottom = _draw_bubble(_action, bottom)
	if _remark != null: bottom = _draw_bubble(_remark, bottom)
	if is_typing: bottom = _draw_dots(bottom)
	for i in range(_said.size() - 1, -1, -1): bottom = _draw_bubble(_said[i], bottom)

func _size_of_slot() -> Vector2: return (slot.get_child(0) as Control).size if slot.get_child_count() > 0 else Vector2.ZERO

# What they say goes above all there is to press, which can become more or less while they say it, like once they want a hug
func follow_slot() -> void: if slot and _slot_size != _size_of_slot(): queue_redraw()

func _takes(wide: float, top: float) -> void: box = box.merge(Rect2(-wide / 2.0, top, wide, -top))

# How much is left, on a bar that turns red once they are tired
func _draw_strength(bottom: float) -> float:
	var size := STRENGTH * Ui.text_scale
	var at := Vector2(-size.x / 2.0, bottom - GAP - size.y).round()
	var corner := roundi(size.y / 2.0)
	draw_style_box(_box(Ui.color(&"tag", 0.75), corner, false), Rect2(at, size))
	var edge := STRENGTH_EDGE * Ui.text_scale
	var inner := size - Vector2.ONE * edge * 2.0
	var is_low := strength < 1.0 - Swimming.TIRES / Swimming.LASTS
	draw_style_box(_box(Ui.color(&"destructive-fill" if is_low else &"ring"), roundi(inner.y / 2.0), false), Rect2(at + Vector2.ONE * edge, Vector2(maxf(inner.y, inner.x * strength), inner.y)))
	_takes(size.x, at.y)
	return at.y

func _draw_bubble(bubble: Bubble, bottom: float) -> float:
	var at := Vector2(-bubble.size.x / 2.0, bottom - GAP - bubble.size.y).round()
	var colors: Array = COLORS[bubble.kind]
	draw_style_box(_box(Ui.color(colors[0]), roundi(bubble.size.y / 2.0) if bubble.kind == &"warning" else CORNER, true), Rect2(at, bubble.size))
	var words_at := at + Vector2(roundf((bubble.size.x - bubble.words.width) / 2.0), BUBBLE_PAD.y)
	bubble.words.draw(get_canvas_item(), words_at, Ui.color(colors[1]))
	if bubble.kind in ICONS:
		# In the middle of the first line
		var side := ICON * Ui.text_scale
		var spot := Vector2(bubble.words.get_line_object_rect(0, bubble.kind).position.x, (bubble.words.get_line_size(0).y - side) / 2.0)
		draw_texture_rect(UiIcon.of(ICONS[bubble.kind]), Rect2(words_at + spot, Vector2.ONE * side), false, Ui.color(&"whisper-foreground" if bubble.kind == &"whisper" else &"white"))
	_takes(bubble.size.x, at.y)
	return at.y

func _draw_dots(bottom: float) -> float:
	var grown := Ui.text_scale
	var wide := (DOTS * DOT + (DOTS - 1) * GAP + DOTS_PAD * 2) * grown
	var at := Vector2(-wide / 2.0, bottom - GAP - DOTS_HIGH * grown).round()
	draw_style_box(_box(Ui.color(&"card"), CORNER, true), Rect2(at, Vector2(wide, DOTS_HIGH * grown)))
	_takes(wide, at.y)
	for i in DOTS:
		if _dots.size() == i:
			_dots.append(RenderingServer.canvas_item_create())
			RenderingServer.canvas_item_set_parent(_dots[i], get_canvas_item())
		RenderingServer.canvas_item_clear(_dots[i])
		var side := DOT * grown + 2.0 / Ui.density
		RenderingServer.canvas_item_add_texture_rect(_dots[i], Rect2(-Vector2.ONE * side / 2.0, Vector2.ONE * side), _round(roundi(side * Ui.density)).get_rid(), false, Ui.color(&"card-foreground"))
		_dots_at[i] = at + Vector2(DOTS_PAD + DOT / 2.0 + i * (DOT + GAP), DOTS_HIGH / 2.0) * grown
	_move_dots()
	return at.y

# Each dot is an item of its own, so nothing has to be drawn anew for it to move
var _dots: Array[RID] = []
var _dots_at := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

# A white dot with soft edges, on a picture this wide, in pixels. All three are drawn at once with it.
static var _round_one: ImageTexture
static func _round(side: int) -> ImageTexture:
	if _round_one and _round_one.get_width() == side: return _round_one
	var picture := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	var middle := Vector2.ONE * (side - 1) / 2.0
	for y in side: for x in side: picture.set_pixel(x, y, Color(1, 1, 1, clampf(side / 2.0 - Vector2(x, y).distance_to(middle), 0.0, 1.0)))
	_round_one = ImageTexture.create_from_image(picture)
	return _round_one

func _move_dots() -> void:
	for i in _dots.size():
		var up := 0.0
		if not Ui.is_calm:
			var done := fposmod(_typed_for - i * DOT_LATER, DOT_ROUND) / DOT_MOVES if _typed_for > i * DOT_LATER else 0.0
			if done < 1.0: up = (1.0 - cos(done * TAU)) / 2.0
		RenderingServer.canvas_item_set_transform(_dots[i], Transform2D(0.0, _dots_at[i] + Vector2(0, -DOT_RISE * up * Ui.text_scale)))
		RenderingServer.canvas_item_set_modulate(_dots[i], Color(1, 1, 1, 1.0 if Ui.is_calm else lerpf(DOT_PALE, 1.0, up)))

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for dot in _dots: RenderingServer.free_rid(dot)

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
