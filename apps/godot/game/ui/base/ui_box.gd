class_name UiBox
extends Control
# Any part of the interface: it's laid out and drawn as its classes say, like an element on Pawfire's page. Only `UiRoot` lays
# them out, once a frame at most, and only what has changed.

# How much wider than its text a line may be found to be, for rounding not to break it
const ROUNDING := 0.75
# What a bar to scroll with takes, on devices with a mouse
const GUTTER := 11.0
const BAR := 6.0

enum { LEAST, MOST }

var classes := "":
	set(text):
		if text == classes and _names: return
		classes = text
		_names = UiClasses.of(text)
		_is_group = " group " in " " + text + " "
		if is_inside_tree(): restyle()
# Parts of its style that only the code knows
var over := {}:
	set(next):
		if next == over: return
		over = next
		_bits = -1
		if is_inside_tree(): restyle()
var style := UiStyle.new()
var ink := UiInk.new()
# Whether it's picked, or switched on
var is_on := false:
	set(next):
		if next == is_on: return
		is_on = next
		if is_inside_tree(): restyle()
var is_disabled := false:
	set(next):
		if next == is_disabled: return
		is_disabled = next
		if is_inside_tree(): restyle()
var on_press := Callable()
# When the pointer comes and goes: gets whether it's there
var on_hover := Callable()
# Any other key while it has the focus. Returns whether it did something with it.
var on_key := Callable()
# What a controller or a screen reader calls it, and what shows after a moment with the mouse
var label := ""
# Kept out of what keys go through, as a click would take the keyboard from a text field
var keeps_focus := false
# Something for the code to find it by
var mark := &""

var is_hovered := false
var is_pressed := false
# Below the one before it, with a line in between
var is_divided := false

var _names: UiClasses
var _bits := -1
var _is_group := false
var _is_dirty := true
var _known_width := -1.0
var _wide := [-1.0, -1.0]
var _tall_of := -1.0
var _tall := 0.0
var _flow: Array[UiBox] = []
var _loose: Array[UiBox] = []
var _has_flow := false
# Where its box is without what it was scrolled by
var place := Vector2.ZERO
var scrolled := 0.0
var scroll_most := 0.0
var _has_bar := false
var _panel: StyleBoxFlat
var _shadows: Array = []
# What is shown right now, on the way to what the style says
var _back := Color.TRANSPARENT
var _line := Color.TRANSPARENT
var _ring := Color.TRANSPARENT
var _from: Array = []
var _change: Tween
var _pop: Tween
var _was_shown := false

func _init(names := "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	if names: classes = names

func _enter_tree() -> void:
	if _names == null: _names = UiClasses.of("")
	restyle()

func _ready() -> void:
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	focus_entered.connect(_focus)
	focus_exited.connect(_focus)

func up() -> UiBox: return get_parent() as UiBox

# --- What it looks like now

# Whether a condition in its classes holds
func holds(condition: String) -> bool:
	match condition:
		"hover": return is_hovered and not is_disabled and Ui.device != &"touch"
		"active": return is_pressed
		"focus": return has_focus()
		"focus-visible": return has_focus() and Ui.shows_focus
		"disabled": return is_disabled
		"on": return is_on
		"off": return not is_on
		"divided": return is_divided
		"first", "last", "odd", "even", "only": return _is_nth(condition)
	if condition.begins_with("not-"): return not holds(condition.substr(4))
	if condition.begins_with("group-"):
		var around := up()
		while around and not around._is_group: around = around.up()
		return around != null and around.holds(condition.substr(6))
	if condition.begins_with("@"):
		var width := around_width()
		var edge: String = condition.substr(1)
		if edge.begins_with("max-"): return width < UiStyle.WIDTHS[edge.substr(4)]
		return width >= UiStyle.WIDTHS[edge]
	if condition.begins_with("is-"): return StringName(condition.substr(3)) in Ui.flags
	return Ui.holds(condition)

func _is_nth(which: String) -> bool:
	var around := up()
	if not around: return which != "even"
	var all := around.shown()
	var at := all.find(self)
	match which:
		"first": return at == 0
		"last": return at == all.size() - 1
		"only": return all.size() == 1
		"even": return at % 2 == 1
	return at % 2 == 0

func goes_by_place() -> bool:
	return _names.conditions.any(func(one: String) -> bool: return one.trim_prefix("not-") in ["first", "last", "odd", "even", "only"])

# How wide what's in the nearest container may be
func around_width() -> float:
	var around := up()
	while around:
		if around.style.is_container: return maxf(0, around._known_width - around._across())
		around = around.up()
	return Ui.size.x

# Works out its style anew, and that of everything in it that goes by it
func restyle(is_all := false) -> void:
	if not _names: return
	var bits := 0
	for i in _names.conditions.size():
		if holds(_names.conditions[i]): bits |= 1 << i
	var around := up()
	var before := style
	var next := style
	if bits != _bits or is_all or _bits < 0:
		next = _names.style(bits)
		if over: next = next.but(over)
		_bits = bits
	var text := (around.ink if around else UiInk.new()).with(next)
	var is_other_text := text != ink and (is_all or not _same_text(text, ink))
	ink = text
	if next != before:
		style = next
		is_clipped_now()
		if next.layout_key != before.layout_key:
			mark_dirty()
			if (next.is_hidden != before.is_hidden or next.position != before.position) and around: around._recount()
		_show(before)
	if is_other_text:
		mark_dirty()
		queue_redraw()
		_text_changed()
	if is_all or is_other_text:
		for child in get_children():
			if child is UiBox: child.restyle(is_all)

func is_clipped_now() -> void:
	clip_contents = style.is_clipped and not _is_text()

func _is_text() -> bool: return false

static func _same_text(a: UiInk, b: UiInk) -> bool:
	return (
		a.size == b.size and a.line == b.line and a.weight == b.weight and a.family == b.family and a.color == b.color and a.align == b.align
		and a.is_one_line == b.is_one_line and a.icon == b.icon and a.scale == b.scale and a.ratio == b.ratio and a.is_tabular == b.is_tabular
		and a.breaks_anywhere == b.breaks_anywhere and a.tracking == b.tracking and a.is_balanced == b.is_balanced
	)

func _text_changed() -> void: pass

# Those in it that go by something around them: whether a group is hovered, or how wide it is
func _tell(about_width: bool) -> void:
	for child in get_children():
		if not child is UiBox: continue
		var box := child as UiBox
		if box._names and (box._names.follows_width if about_width else box._names.follows_group): box.restyle()
		if (about_width and box.style.is_container) or (not about_width and box._is_group): continue
		box._tell(about_width)

func _recount() -> void:
	_has_flow = false
	mark_dirty()

# --- Showing it

func _show(before: UiStyle) -> void:
	mouse_default_cursor_shape = style.cursor
	visible = not style.is_hidden
	top_level = style.position == &"fixed"
	z_index = style.is_above
	var is_shown := style.is_invisible
	self_modulate.a = 0.0 if is_shown else 1.0
	_set_filter()
	var is_smooth := style.changes != &"" and _was_shown and not Ui.is_calm and is_visible_in_tree()
	_was_shown = true
	if _change: _change.kill()
	var alpha := 0.0 if style.is_invisible and get_child_count() else style.opacity
	if is_smooth:
		_from = [_back, _line, _ring, modulate.a, scale, before.move_x, before.move_y]
		_change = create_tween()
		_change.tween_method(_blend.bind(alpha), 0.0, 1.0, style.time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_back = style.back
		_line = style.line_color if style.line_color.a or not _has_lines() else Ui.color(&"border")
		_ring = style.ring_color
		if not (_pop and _pop.is_running()):
			modulate.a = alpha
			scale = Vector2(style.scale_x, style.scale_y)
	if style.animation != before.animation: _animate()
	rotation = style.turn
	_panel = null
	queue_redraw()

func _has_lines() -> bool: return style.line_left + style.line_top + style.line_right + style.line_bottom > 0

func _blend(part: float, alpha: float) -> void:
	_back = _mix(_from[0], style.back, part)
	_line = _mix(_from[1], style.line_color if style.line_color.a or not _has_lines() else Ui.color(&"border"), part)
	_ring = _mix(_from[2], style.ring_color, part)
	modulate.a = lerpf(_from[3], alpha, part)
	scale = (_from[4] as Vector2).lerp(Vector2(style.scale_x, style.scale_y), part)
	if style.changes in [&"all", &"transform"]:
		position = place + Vector2(
			lerpf(UiLength.of(_from[5], size.x), UiLength.of(style.move_x, size.x), part), lerpf(UiLength.of(_from[6], size.y), UiLength.of(style.move_y, size.y), part)
		) - UiLength.of(style.move_x, size.x) * Vector2.RIGHT - UiLength.of(style.move_y, size.y) * Vector2.DOWN
	_panel = null
	queue_redraw()

# As browsers do it, where nothing has no color of its own
static func _mix(from: Color, to: Color, part: float) -> Color:
	if from.a == 0.0: from = Color(to, 0)
	if to.a == 0.0: to = Color(from, 0)
	return from.lerp(to, part)

func _animate() -> void:
	if _pop: _pop.kill()
	_pop = null
	modulate.a = style.opacity
	if Ui.is_calm or not is_inside_tree(): return
	match style.animation:
		&"pop":
			modulate.a = 0
			scale = Vector2.ONE * 0.85
			_pop = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			_pop.tween_property(self, "modulate:a", style.opacity, 0.12)
			_pop.tween_property(self, "scale", Vector2(style.scale_x, style.scale_y), 0.12)
		&"pulse":
			_pop = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_pop.tween_property(self, "modulate:a", 0.5, 1.0)
			_pop.tween_property(self, "modulate:a", 1.0, 1.0)

func _set_filter() -> void:
	var is_used := on_press.is_valid() or on_hover.is_valid() or _is_group or "hover" in _names.conditions or style.scrolls or label
	var takes := style.takes_pointer
	var filter := Control.MOUSE_FILTER_IGNORE
	if takes == UiStyle.END: filter = Control.MOUSE_FILTER_STOP
	elif takes != UiStyle.START and is_used and not is_disabled: filter = Control.MOUSE_FILTER_PASS
	mouse_filter = filter
	var is_reached := on_press.is_valid() and not is_disabled and not keeps_focus
	focus_mode = Control.FOCUS_ALL if is_reached else Control.FOCUS_CLICK if on_key.is_valid() else Control.FOCUS_NONE

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if not _panel: _panel = _make_panel()
	# What is cut off at its edges can't draw around them itself
	if not clip_contents: _draw_shadows(self, Vector2.ZERO)
	for child in get_children():
		if child is UiBox and child.clip_contents and child.style.shadow and child.visible: child._draw_shadows(self, child.position)
	var width := _ring_width()
	if width > 0: draw_style_box(_around(width, 0, _ring), rect.grow(width))
	if _back.a or _line.a and _has_lines(): draw_style_box(_panel, rect)
	if style.is_dashed: _draw_dashes()
	if is_divided:
		var line := 1.0
		draw_rect(Rect2(0, 0, size.x, line), Ui.color(&"border"))
	var outline := style.outline
	var gap := style.outline_gap
	var color := style.outline_color
	if has_focus() and Ui.shows_focus and Ui.device == &"pad" and on_press.is_valid(): 
		outline = 3
		gap = 3
		color = Ui.color(&"ring")
	if outline > 0: draw_style_box(_around(outline, gap, color), rect.grow(outline + gap))
	_draw_inside()
	if _has_bar: _draw_bar()

func _draw_shadows(on: UiBox, at: Vector2) -> void:
	if not _panel: _panel = _make_panel()
	for one: Array in _shadows: on.draw_style_box(one[0], Rect2(at + one[1], size).grow(one[2]))

func _draw_inside() -> void: pass

func _ring_width() -> float: return style.ring

func _make_panel() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = _back
	panel.draw_center = _back.a > 0
	panel.border_color = _line if not style.is_dashed else Color.TRANSPARENT
	if not style.is_dashed:
		panel.border_width_left = roundi(style.line_left)
		panel.border_width_top = roundi(style.line_top)
		panel.border_width_right = roundi(style.line_right)
		panel.border_width_bottom = roundi(style.line_bottom)
	_round(panel, 0)
	_shadows.clear()
	# Those of Tailwind: how far down, how blurred, how much larger and how dark
	const KINDS: Array = [
		[], [[1, 2, 0, 0.05]], [[1, 3, 0, 0.1], [1, 2, -1, 0.1]], [[4, 6, -1, 0.1], [2, 4, -2, 0.1]], [[10, 15, -3, 0.1], [4, 6, -4, 0.1]],
		[[20, 25, -5, 0.1], [8, 10, -6, 0.1]],
	]
	for kind: Array in KINDS[style.shadow]:
		var blur: float = kind[1]
		var shade := StyleBoxFlat.new()
		shade.draw_center = false
		shade.shadow_color = Color(0, 0, 0, kind[3])
		# It fades over about this much, half of it inside of the edge
		shade.shadow_size = ceili(blur * 1.1)
		var inset := kind[2] - shade.shadow_size / 2.0 as float
		_round(shade, inset)
		_shadows.append([shade, Vector2(0, kind[0]), inset])
	return panel

func _around(width: float, gap: float, color: Color) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.draw_center = false
	panel.border_color = color
	panel.set_border_width_all(roundi(width))
	_round(panel, width + gap)
	return panel

func _round(panel: StyleBoxFlat, more: float) -> void:
	var most := minf(size.x, size.y) / 2
	panel.corner_radius_top_left = _radius(style.radius_tl, most, more)
	panel.corner_radius_top_right = _radius(style.radius_tr, most, more)
	panel.corner_radius_bottom_right = _radius(style.radius_br, most, more)
	panel.corner_radius_bottom_left = _radius(style.radius_bl, most, more)
	panel.corner_detail = 12
	panel.anti_aliasing_size = 1.0 / Ui.density

static func _radius(radius: float, most: float, more: float) -> int: return maxi(0, roundi(minf(radius, most) + more)) if radius else 0

func _draw_dashes() -> void:
	var color := _line
	var radius := minf(style.radius_tl, minf(size.x, size.y) / 2) - 0.5
	var points := PackedVector2Array()
	var inner := Rect2(Vector2.ONE * 0.5, size - Vector2.ONE)
	for corner in 4:
		var middle := Vector2(inner.end.x - radius if corner in [0, 1] else inner.position.x + radius, inner.end.y - radius if corner in [1, 2] else inner.position.y + radius)
		for step in 9: points.append(middle + Vector2.from_angle((corner - 1 + step / 8.0) * PI / 2) * radius)
	points.append(points[0])
	const DASH := 3.0
	var walked := 0.0
	for i in points.size() - 1:
		var way := points[i + 1] - points[i]
		var length := way.length()
		var at := 0.0
		while at < length:
			var phase := fmod(walked + at, DASH * 2)
			var end := minf(length, at + (DASH - phase if phase < DASH else DASH * 2 - phase))
			if phase < DASH: draw_line(points[i] + way * at / length, points[i] + way * end / length, color, style.line_top)
			at = maxf(end, at + 0.01)
		walked += length

func _draw_bar() -> void:
	var whole := size.y - style.line_top - style.line_bottom
	var length := maxf(24, whole * whole / (whole + scroll_most))
	var at := style.line_top + (whole - length) * (scrolled / scroll_most if scroll_most else 0.0)
	var bar := StyleBoxFlat.new()
	bar.bg_color = Ui.color(&"input")
	bar.set_corner_radius_all(3)
	draw_style_box(bar, Rect2(size.x - style.line_right - (GUTTER + BAR) / 2, at + 2, BAR, length - 4))

# --- Laying it out

func mark_dirty() -> void:
	_wide = [-1.0, -1.0]
	_tall_of = -1.0
	if _is_dirty:
		if Ui.root: Ui.root.is_dirty = true
		return
	_is_dirty = true
	var around := up()
	if around: around.mark_dirty()
	elif Ui.root: Ui.root.is_dirty = true

func _across() -> float: return style.pad_left + style.pad_right + style.line_left + style.line_right
func _down() -> float: return style.pad_top + style.pad_bottom + style.line_top + style.line_bottom + (1.0 if is_divided else 0.0)

# Everything in it that is there, in the order it's seen in
func shown() -> Array[UiBox]:
	if not _has_flow: _count()
	return _flow

func _count() -> void:
	_flow = []
	_loose = []
	_has_flow = true
	for child in get_children():
		if not child is UiBox or child.is_queued_for_deletion(): continue
		var box := child as UiBox
		if box.style.is_hidden: continue
		if box.style.position in [&"static", &"relative"]: _flow.append(box)
		else: _loose.append(box)
	if style.is_reversed: _flow.reverse()
	for i in _flow.size():
		var is_below := style.divides and i > 0
		if _flow[i].is_divided != is_below:
			_flow[i].is_divided = is_below
			_flow[i]._tall_of = -1
			_flow[i]._is_dirty = true
			_flow[i].queue_redraw()

static func _px(length: Vector2, whole: float) -> float: return length.x + length.y * whole if length.y else length.x

# Between the least and the most that its style allows
func fit_width(width: float, whole: float) -> float:
	var s := style
	if s.max_width.x != INF: width = minf(width, _px(s.max_width, whole))
	if s.min_width.x != INF: width = maxf(width, _px(s.min_width, whole))
	return width

func fit_height(height: float, whole: float) -> float:
	var s := style
	if s.max_height.x != INF and (whole == whole or s.max_height.y == 0.0): height = minf(height, _px(s.max_height, whole))
	if s.min_height.x != INF and (whole == whole or s.min_height.y == 0.0): height = maxf(height, _px(s.min_height, whole))
	return height

# How wide it wants to be: with every line broken wherever it can be, or none
func wide(which: int) -> float:
	if _wide[which] >= 0: return _wide[which]
	var s := style
	var width := 0.0
	if s.width.x != INF and s.width.y == 0.0: width = s.width.x
	elif s.aspect > 0 and s.height.x != INF and s.height.y == 0.0: width = s.height.x * s.aspect
	else: width = _content_wide(which) + _across()
	if s.max_width.x != INF and s.max_width.y == 0.0: width = minf(width, s.max_width.x)
	if s.min_width.x != INF and s.min_width.y == 0.0: width = maxf(width, s.min_width.x)
	_wide[which] = width
	return width

func _margins_x() -> float: return (style.margin_left if style.margin_left != INF else 0.0) + (style.margin_right if style.margin_right != INF else 0.0)
func _margins_y() -> float: return (style.margin_top if style.margin_top != INF else 0.0) + (style.margin_bottom if style.margin_bottom != INF else 0.0)

func _content_wide(which: int) -> float:
	var all := shown()
	var width := 0.0
	match style.display:
		UiStyle.ROW when which == MOST or not style.wraps:
			for box in all: width += box.wide(which) + box._margins_x()
			width += style.gap_x * maxi(0, all.size() - 1)
		UiStyle.GRID:
			var tracks := _tracks(INF)
			var widths := PackedFloat32Array()
			widths.resize(tracks.size())
			var at := 0
			for box in all:
				var span := mini(box.style.span, tracks.size())
				if at % tracks.size() + span > tracks.size(): at += tracks.size() - at % tracks.size()
				if span == 1: widths[at % tracks.size()] = maxf(widths[at % tracks.size()], box.wide(which) + box._margins_x())
				at += span
			var share := 0.0
			for i in tracks.size():
				if tracks[i].y > 0: share = maxf(share, widths[i] / tracks[i].y)
			for i in tracks.size(): width += tracks[i].x if tracks[i].x >= 0 else share * tracks[i].y if tracks[i].y > 0 else widths[i]
			width += style.gap_x * (tracks.size() - 1)
			for box in all:
				if box.style.span > 1: width = maxf(width, box.wide(which) + box._margins_x())
		_:
			for box in all: width = maxf(width, box.wide(which) + box._margins_x())
	return width

# How high it is by itself when it's this wide
func tall(width: float) -> float:
	if _tall_of == width: return _tall
	_know_width(width)
	var s := style
	var height := 0.0
	if s.height.x != INF and s.height.y == 0.0: height = s.height.x
	elif s.aspect > 0 and s.height.x == INF: height = width / s.aspect
	else: height = _content_tall(width - _across()) + _down()
	height = fit_height(height, NAN)
	_tall_of = width
	_tall = height
	return height

func _know_width(width: float) -> void:
	if not style.is_container or width == _known_width: return
	_known_width = width
	_tell(true)

func _content_tall(width: float) -> float: return _lay(width, NAN, false)

# Where the first line of text in it is written
func baseline(width: float) -> float:
	var all := shown()
	if not all: return tall(width)
	var top := style.pad_top + style.line_top
	return top + all[0].baseline(all[0].wide(MOST))

# Takes its place, and gives everything in it theirs
func arrange(width: float, height: float) -> void:
	_know_width(width)
	var is_other_size := absf(size.x - width) > 0.01 or absf(size.y - height) > 0.01
	if not _is_dirty and not is_other_size: return
	if is_other_size:
		size = Vector2(width, height)
		_panel = null
	pivot_offset = size * style.origin
	_is_dirty = false
	_lay_inside(width, height)
	queue_redraw()

func _lay_inside(width: float, height: float) -> void:
	_has_flow = false
	shown()
	var inner := width - _across()
	var room := height - _down()
	if style.scrolls:
		var takes_room := style.keeps_gutter and not Ui.is_coarse
		if takes_room: inner -= GUTTER
		var whole := _lay(inner, room, true)
		_has_bar = whole > room + 0.5 and not Ui.is_coarse
		if _has_bar and not takes_room: whole = _lay(inner - GUTTER, room, true)
		scroll_most = maxf(0, whole - room)
		scrolled = clampf(scrolled, 0, scroll_most)
		_follow_scroll()
	elif style.scrolls_aside:
		var whole := _lay(inner, room, true)
		scroll_most = maxf(0, whole - room)
	else: _lay(inner, room, true)
	for box in _loose: _lay_loose(box, width, height)

# Puts one in its place: from the edges of what's in this box
func _put(box: UiBox, x: float, y: float, width: float, height: float) -> void:
	var density := Ui.density
	var left := x + style.pad_left + style.line_left
	var top := y + style.pad_top + style.line_top + (1.0 if is_divided else 0.0)
	var at := Vector2(roundf(left * density), roundf(top * density)) / density
	var end := Vector2(roundf((left + width) * density), roundf((top + height) * density)) / density
	box.place = at + Vector2(_px(box.style.move_x, width), _px(box.style.move_y, height))
	box.position = box.place - Vector2(0, scrolled if style.scrolls else 0.0)
	box.arrange(end.x - at.x, end.y - at.y)

func _lay(width: float, height: float, is_final: bool) -> float:
	match style.display:
		UiStyle.ROW: return _lay_row(width, height, is_final)
		UiStyle.GRID: return _lay_grid(width, height, is_final)
	return _lay_column(width, height, is_final)

# How wide something is that may be as wide as this
func _width_in(box: UiBox, room: float, is_stretched: bool) -> float:
	var s := box.style
	var free := room - box._margins_x()
	var width := free
	if s.width.x != INF: width = _px(s.width, room)
	elif s.aspect > 0 and s.height.x != INF and s.height.y == 0.0: width = s.height.x * s.aspect
	elif s.width_kind == UiStyle.MAX: width = box.wide(MOST)
	elif not is_stretched or s.width_kind == UiStyle.FIT or s.margin_left == INF or s.margin_right == INF:
		width = minf(maxf(box.wide(LEAST), free), box.wide(MOST))
	return box.fit_width(width, room)

# The place of something along one side, by how it's aligned
static func _aside(align: int, room: float, taken: float, before: float, after: float) -> float:
	if before == INF or after == INF:
		var free := room - taken - (0.0 if before == INF else before) - (0.0 if after == INF else after)
		if before == INF: return free / 2 if after == INF else free
		return before
	match align:
		UiStyle.CENTER: return before + (room - taken - before - after) / 2
		UiStyle.END: return room - taken - after
	return before

# How much each of them gets of a side: what they want, and their share of what's left or missing
static func _share(wants: PackedFloat32Array, least: PackedFloat32Array, most: PackedFloat32Array, grows: PackedFloat32Array, shrinks: PackedFloat32Array, free: float) -> PackedFloat32Array:
	var sizes := wants.duplicate()
	var count := wants.size()
	var is_growing := free > 0
	var is_done: Array[bool] = []
	is_done.resize(count)
	for tries in count + 1:
		var all := 0.0
		var left := free
		for i in count:
			if is_done[i]: left -= sizes[i] - wants[i]
			else: all += grows[i] if is_growing else shrinks[i] * wants[i]
		if all <= 0: break
		var is_changed := false
		for i in count:
			if is_done[i]: continue
			var part := (grows[i] if is_growing else shrinks[i] * wants[i]) / all
			var next := wants[i] + left * part * (minf(1.0, all) if is_growing else 1.0)
			sizes[i] = clampf(next, least[i], most[i])
			if absf(sizes[i] - next) > 0.001:
				is_done[i] = true
				is_changed = true
		if not is_changed: break
	return sizes

func _lay_row(width: float, height: float, is_final: bool) -> float:
	var all := shown()
	if not all: return 0
	var lines: Array[Array] = [[]]
	var taken := 0.0
	for box in all:
		var s := box.style
		var base := 0.0
		if s.basis.x != INF: base = _px(s.basis, width)
		elif s.width.x != INF: base = _px(s.width, width)
		else: base = box.wide(MOST)
		var least := 0.0
		if s.min_width.x != INF: least = _px(s.min_width, width)
		elif not s.is_clipped:
			least = box.wide(LEAST)
			if s.width.x != INF: least = minf(least, _px(s.width, width))
		var most := INF if s.max_width.x == INF else _px(s.max_width, width)
		var hypothetical := clampf(base, minf(least, most), most)
		var outer := hypothetical + box._margins_x()
		if style.wraps and lines[-1] and taken + style.gap_x + outer > width + ROUNDING:
			lines.append([])
			taken = 0
		if lines[-1]: taken += style.gap_x
		taken += outer
		lines[-1].append([box, base, least, most])
	var y := 0.0
	for n in lines.size():
		var line := lines[n]
		var count := line.size()
		var wants := PackedFloat32Array()
		var least := PackedFloat32Array()
		var most := PackedFloat32Array()
		var grows := PackedFloat32Array()
		var shrinks := PackedFloat32Array()
		var free := width - style.gap_x * (count - 1)
		var autos := 0
		for one: Array in line:
			var box: UiBox = one[0]
			wants.append(one[1])
			least.append(minf(one[2], one[3]))
			most.append(one[3])
			grows.append(box.style.grow)
			shrinks.append(box.style.shrink)
			free -= one[1] + box._margins_x()
			autos += int(box.style.margin_left == INF) + int(box.style.margin_right == INF)
		var widths := _share(wants, least, most, grows, shrinks, free)
		free = width - style.gap_x * (count - 1)
		var heights := PackedFloat32Array()
		var highest := 0.0
		var line_base := 0.0
		for i in count:
			var box: UiBox = line[i][0]
			free -= widths[i] + box._margins_x()
			var own := box.fit_height(_px(box.style.height, height), height) if box.style.height.x != INF and (box.style.height.y == 0.0 or height == height) else box.tall(widths[i])
			if height == height: own = box.fit_height(own, height)
			heights.append(own)
			highest = maxf(highest, own + box._margins_y())
			if style.align == UiStyle.BASELINE: line_base = maxf(line_base, box.baseline(widths[i]))
		if style.align == UiStyle.BASELINE:
			for i in count: highest = maxf(highest, heights[i] + line_base - (line[i][0] as UiBox).baseline(widths[i]))
		if height == height and lines.size() == 1: highest = height
		if is_final:
			var x := 0.0
			var between := style.gap_x
			free = maxf(0, free) if style.justify == UiStyle.BETWEEN else free
			if autos == 0:
				match style.justify:
					UiStyle.CENTER: x = free / 2
					UiStyle.END: x = free
					UiStyle.BETWEEN when count > 1: between += free / (count - 1)
			for i in count:
				var box: UiBox = line[i][0]
				var s := box.style
				var align := s.self_align if s.self_align != UiStyle.AUTO else style.align
				var own := heights[i]
				var is_auto := s.margin_top == INF or s.margin_bottom == INF
				if align == UiStyle.STRETCH and not is_auto and s.height.x == INF and s.aspect == 0.0: own = box.fit_height(highest - box._margins_y(), highest)
				var before := s.margin_left if s.margin_left != INF else maxf(0, free) / autos
				var top := line_base - box.baseline(widths[i]) if align == UiStyle.BASELINE else _aside(align, highest, own, s.margin_top, s.margin_bottom)
				_put(box, x + before, y + top, widths[i], own)
				x += before + widths[i] + (s.margin_right if s.margin_right != INF else maxf(0, free) / autos) + between
		y += highest + (style.gap_y if n < lines.size() - 1 else 0.0)
	return y

func _lay_column(width: float, height: float, is_final: bool) -> float:
	var all := shown()
	if not all: return 0
	var count := all.size()
	var widths := PackedFloat32Array()
	var wants := PackedFloat32Array()
	var least := PackedFloat32Array()
	var most := PackedFloat32Array()
	var grows := PackedFloat32Array()
	var shrinks := PackedFloat32Array()
	var is_known := height == height
	var taken := style.gap_y * (count - 1)
	var autos := 0
	for box in all:
		var s := box.style
		var align := s.self_align if s.self_align != UiStyle.AUTO else style.align
		var own := _width_in(box, width, align == UiStyle.STRETCH)
		widths.append(own)
		var natural := 0.0
		if s.height.x != INF and (s.height.y == 0.0 or is_known): natural = _px(s.height, height)
		else: natural = box.tall(own)
		var base := _px(s.basis, height) if s.basis.x != INF and is_known else natural
		var low := 0.0
		if s.min_height.x != INF and (s.min_height.y == 0.0 or is_known): low = _px(s.min_height, height)
		elif not s.is_clipped: low = minf(natural, box.tall(own)) if s.height.x != INF else natural
		var high := INF
		if s.max_height.x != INF and (s.max_height.y == 0.0 or is_known): high = _px(s.max_height, height)
		wants.append(base if is_known else clampf(base, minf(low, high), high))
		least.append(minf(low, high))
		most.append(high)
		grows.append(s.grow)
		shrinks.append(s.shrink)
		autos += int(s.margin_top == INF) + int(s.margin_bottom == INF)
		taken += wants[-1] + box._margins_y()
	var heights := wants
	if is_known:
		heights = _share(wants, least, most, grows, shrinks, height - taken)
		taken = style.gap_y * (count - 1)
		for i in count: taken += heights[i] + all[i]._margins_y()
	if not is_final: return taken
	var free := height - taken
	var y := 0.0
	var between := style.gap_y
	if autos == 0 and free > 0:
		match style.justify:
			UiStyle.CENTER: y = free / 2
			UiStyle.END: y = free
			UiStyle.BETWEEN when count > 1: between += free / (count - 1)
	for i in count:
		var box := all[i]
		var s := box.style
		var align := s.self_align if s.self_align != UiStyle.AUTO else style.align
		y += s.margin_top if s.margin_top != INF else maxf(0, free) / autos
		_put(box, _aside(align, width, widths[i], s.margin_left, s.margin_right), y, widths[i], heights[i])
		y += heights[i] + (s.margin_bottom if s.margin_bottom != INF else maxf(0, free) / autos) + between
	return taken

# The columns of a grid: pixels in x, or a share of what's left in y. Neither is as wide as what's in it.
func _tracks(width: float) -> Array[Vector2]:
	var tracks: Array[Vector2] = []
	var text := style.columns
	if text == "": return [Vector2(-1, 1)]
	if text.is_valid_int():
		for i in int(text): tracks.append(Vector2(-1, 1))
		return tracks
	if text.begins_with("repeat(auto-fill,minmax("):
		var least := UiLength.read(text.trim_prefix("repeat(auto-fill,minmax(").get_slice(",", 0)).x
		for i in maxi(1, floori((width + style.gap_x) / (least + style.gap_x)) if width != INF else 1): tracks.append(Vector2(-1, 1))
		return tracks
	for part in text.split("_", false):
		if part.ends_with("fr"): tracks.append(Vector2(-1, float(part)))
		elif part.begins_with("minmax(0"): tracks.append(Vector2(-1, float(part.get_slice(",", 1))))
		elif part == "auto": tracks.append(Vector2(-1, 0))
		else: tracks.append(Vector2(UiLength.read(part).x, 0))
	return tracks

func _lay_grid(width: float, height: float, is_final: bool) -> float:
	var all := shown()
	if not all: return 0
	var tracks := _tracks(width)
	var columns := tracks.size()
	var spots: Array[Vector3i] = []
	var at := 0
	for box in all:
		var span := mini(box.style.span, columns)
		if at % columns + span > columns: at += columns - at % columns
		spots.append(Vector3i(at % columns, at / columns, span))
		at += span
	var widths := PackedFloat32Array()
	var free := width - style.gap_x * (columns - 1)
	var shares := 0.0
	for i in columns:
		var own := tracks[i].x
		if own < 0 and tracks[i].y == 0.0:
			own = 0
			for n in all.size():
				if spots[n].x == i and spots[n].z == 1: own = maxf(own, all[n].wide(MOST) + all[n]._margins_x())
		if tracks[i].y > 0: shares += tracks[i].y
		else: free -= own
		widths.append(own)
	for i in columns:
		if tracks[i].y > 0: widths[i] = maxf(0, free) * tracks[i].y / shares
	var starts := PackedFloat32Array([0.0])
	for i in columns: starts.append(starts[i] + widths[i] + style.gap_x)
	var count := spots[-1].y + 1
	var highs := PackedFloat32Array()
	highs.resize(count)
	var is_centered := style.justify == UiStyle.CENTER
	var owns := PackedVector2Array()
	for n in all.size():
		var box := all[n]
		var spot := spots[n]
		var room := starts[spot.x + spot.z] - style.gap_x - starts[spot.x]
		var own := _width_in(box, room, not is_centered and box.style.self_justify == UiStyle.AUTO)
		var its := box.style.height.x if box.style.height.x != INF and box.style.height.y == 0.0 else box.tall(own)
		owns.append(Vector2(own, its))
		highs[spot.y] = maxf(highs[spot.y], its + box._margins_y())
	var taken := style.gap_y * (count - 1)
	for high in highs: taken += high
	if height == height and style.rows == "minmax(0,1fr)": highs[0] = height
	elif height == height and height > taken and style.content != UiStyle.START:
		for i in count: highs[i] += (height - taken) / count
	if not is_final: return taken
	var tops := PackedFloat32Array([0.0])
	for i in count: tops.append(tops[i] + highs[i] + style.gap_y)
	for n in all.size():
		var box := all[n]
		var s := box.style
		var spot := spots[n]
		var room := starts[spot.x + spot.z] - style.gap_x - starts[spot.x]
		var own := owns[n]
		var align := s.self_align if s.self_align != UiStyle.AUTO else style.align
		if s.height.y: own.y = _px(s.height, highs[spot.y])
		elif align == UiStyle.STRETCH and s.height.x == INF and s.aspect == 0.0 and s.margin_top != INF and s.margin_bottom != INF: own.y = highs[spot.y] - box._margins_y()
		own.y = box.fit_height(own.y, highs[spot.y])
		var aside := s.self_justify if s.self_justify != UiStyle.AUTO else UiStyle.CENTER if is_centered else UiStyle.START
		_put(box, starts[spot.x] + _aside(aside, room, own.x, s.margin_left, s.margin_right), tops[spot.y] + _aside(align, highs[spot.y], own.y, s.margin_top, s.margin_bottom), own.x, own.y)
	return tops[-1] - style.gap_y if height != height or style.rows == "" else height

# One that isn't in line with the others: at the edges that its style names
func _lay_loose(box: UiBox, width: float, height: float) -> void:
	var s := box.style
	var whole := Vector2(width - style.line_left - style.line_right, height - style.line_top - style.line_bottom)
	var start := Vector2(style.line_left, style.line_top)
	if s.position == &"fixed":
		whole = Ui.size
		start = Vector2.ZERO
	var from := Vector2(_px(s.left, whole.x), _px(s.top, whole.y))
	var to := Vector2(_px(s.right, whole.x), _px(s.bottom, whole.y))
	var has_left := s.left.x != INF
	var has_right := s.right.x != INF
	var has_top := s.top.x != INF
	var has_bottom := s.bottom.x != INF
	var room := whole.x - (from.x if has_left else 0.0) - (to.x if has_right else 0.0)
	var own_width := 0.0
	if s.width.x != INF: own_width = _px(s.width, whole.x)
	elif has_left and has_right and s.width_kind == UiStyle.NATURAL: own_width = room - box._margins_x()
	elif s.width_kind == UiStyle.MAX: own_width = box.wide(MOST)
	else: own_width = minf(maxf(box.wide(LEAST), room - box._margins_x()), box.wide(MOST))
	own_width = box.fit_width(own_width, whole.x)
	var down := whole.y - (from.y if has_top else 0.0) - (to.y if has_bottom else 0.0)
	var own_height := 0.0
	if s.height.x != INF: own_height = _px(s.height, whole.y)
	elif has_top and has_bottom and not s.fits_height and s.aspect == 0.0: own_height = down - box._margins_y()
	else: own_height = box.tall(own_width)
	own_height = box.fit_height(own_height, whole.y)
	var x := _loose_at(has_left, has_right, from.x, to.x, whole.x, own_width, s.margin_left, s.margin_right, style.pad_left)
	var y := _loose_at(has_top, has_bottom, from.y, to.y, whole.y, own_height, s.margin_top, s.margin_bottom, style.pad_top)
	var density := Ui.density
	var at := Vector2(roundf((start.x + x) * density), roundf((start.y + y) * density)) / density
	var move := Vector2(_px(s.move_x, own_width), _px(s.move_y, own_height))
	box.place = at + Vector2(roundf(move.x * density), roundf(move.y * density)) / density
	box.position = box.place
	box.arrange(own_width, own_height)

static func _loose_at(has_from: bool, has_to: bool, from: float, to: float, whole: float, own: float, before: float, after: float, usual: float) -> float:
	if has_from and has_to and (before == INF or after == INF):
		var free := whole - from - to - own
		if before == INF and after == INF: return from + free / 2
		return from + free if before == INF else from + before
	var room := before if before != INF else 0.0
	if has_from: return from + room
	if has_to: return whole - to - own - (after if after != INF else 0.0)
	return usual + room

# --- Scrolling

func scroll_to(to: float) -> void:
	to = clampf(to, 0, scroll_most)
	if to == scrolled: return
	scrolled = to
	_follow_scroll()
	queue_redraw()
	scrolled_to.emit(to)

signal scrolled_to(to: float)

func _follow_scroll() -> void:
	for box in shown(): box.position = box.place - Vector2(0, scrolled)

# Has something in it in sight
func reveal(rect: Rect2, room := 0.0) -> void:
	var top := rect.position.y - global_position.y - room
	var bottom := rect.end.y - global_position.y + room
	if top < 0: scroll_to(scrolled + top)
	elif bottom > size.y: scroll_to(scrolled + bottom - size.y)

# --- The pointer and the keyboard

func _hover(is_in: bool) -> void:
	if is_hovered == is_in: return
	is_hovered = is_in
	if not is_in: is_pressed = false
	restyle()
	if _is_group: _tell(false)
	if on_hover.is_valid(): on_hover.call(is_in)
	if label and Ui.root: Ui.root.hint(self if is_in else null)

func _focus() -> void:
	restyle()
	queue_redraw()
	if _is_group: _tell(false)
	if has_focus() and Ui.shows_focus and Ui.root: Ui.root.show_focused(self)

func press() -> void:
	if is_disabled or not on_press.is_valid(): return
	on_press.call()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and on_press.is_valid() and not is_disabled:
			accept_event()
			if event.pressed:
				is_pressed = true
				restyle()
			elif is_pressed:
				is_pressed = false
				restyle()
				if Rect2(Vector2.ZERO, size).has_point(event.position): press()
		elif style.scrolls and scroll_most > 0 and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var step: float = 100 * (event.factor if event.factor else 1.0)
			scroll_to(scrolled + (step if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step))
			accept_event()
	elif event is InputEventPanGesture and style.scrolls: scroll_to(scrolled + event.delta.y * 20)
	elif event is InputEventKey and event.pressed:
		if on_key.is_valid() and on_key.call(event): accept_event()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] and not event.echo and on_press.is_valid():
			accept_event()
			press()
