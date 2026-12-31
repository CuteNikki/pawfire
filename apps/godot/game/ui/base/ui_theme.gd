class_name UiTheme
# How everything looks: Godot's own controls in Pawfire's colors, round corners and fonts. The kinds of each control are theme
# variations, named below.

const RADIUS_SMALL := 7
const RADIUS := 11
const RADIUS_LARGE := 14
const RADIUS_PANEL := 22
# What's in the corner of something round is less round by the gap between them, or that isn't as wide around the corner. See
# tests/corners.gd, which measures all of it.
const POPOVER_ROOM := 4
const IN_POPOVER := RADIUS - POPOVER_ROOM
const CHAT_ROOM := 6
const IN_CHAT := RADIUS_PANEL - CHAT_ROOM
const ROUND := 100

const TEXT := 14
const TEXT_SMALL := 12
const TEXT_LARGE := 16
const TITLE := 24
const TITLE_SMALL := 20

static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font = UiFonts.of(&"sans", 400)
	theme.default_font_size = TEXT
	_labels(theme)
	_buttons(theme)
	_panels(theme)
	_fields(theme)
	_scrolls(theme)
	return theme

static func box(color: Color, radius: int, room := Vector4.ZERO) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.anti_aliasing_size = 1.0 / Ui.density
	style.content_margin_left = room.x
	style.content_margin_top = room.y
	style.content_margin_right = room.z
	style.content_margin_bottom = room.w
	return style

static func lined(style: StyleBoxFlat, color: Color, width := 1) -> StyleBoxFlat:
	style.border_color = color
	style.set_border_width_all(width)
	# Smooth corners have some of what's inside of them, also if that can't be seen: it would be white
	if style.bg_color.a == 0: style.bg_color = Color(color, 0)
	return style

static func shaded(style: StyleBoxFlat, size: int, down: float, alpha := 0.12) -> StyleBoxFlat:
	style.shadow_color = Color(0, 0, 0, alpha)
	style.shadow_size = size
	style.shadow_offset = Vector2(0, down)
	return style

static func sides(across: float, down: float) -> Vector4: return Vector4(across, down, across, down)

static func _label(theme: Theme, name: StringName, size: int, weight: int, color: StringName, family := &"sans") -> void:
	theme.set_type_variation(name, &"Label")
	theme.set_font(&"font", name, UiFonts.of(family, weight))
	theme.set_font_size(&"font_size", name, size)
	theme.set_color(&"font_color", name, Ui.color(color))

static func _labels(theme: Theme) -> void:
	theme.set_color(&"font_color", &"Label", Ui.color(&"foreground"))
	theme.set_constant(&"line_spacing", &"Label", 0)
	_label(theme, &"Bold", TEXT, 700, &"foreground")
	_label(theme, &"BoldLarge", TEXT_LARGE, 700, &"foreground")
	for on in KeyCap.COLORS: _label(theme, StringName("KeyName" + on), TEXT, 800, KeyCap.COLORS[on][1])
	_label(theme, &"Large", TEXT_LARGE, 400, &"foreground")
	_label(theme, &"Muted", TEXT, 400, &"muted-foreground")
	_label(theme, &"MutedLarge", TEXT_LARGE, 400, &"muted-foreground")
	_label(theme, &"MutedNumber", TEXT, 400, &"muted-foreground")
	theme.set_font(&"font", &"MutedNumber", UiFonts.of(&"sans", 400, true))
	_label(theme, &"MutedBold", TEXT, 700, &"muted-foreground")
	_label(theme, &"Small", TEXT_SMALL, 400, &"muted-foreground")
	_label(theme, &"SmallBold", TEXT_SMALL, 700, &"muted-foreground")
	_label(theme, &"SmallInk", TEXT_SMALL, 700, &"foreground")
	_label(theme, &"Title", TITLE, 400, &"foreground", &"display")
	# To be read letter by letter
	_label(theme, &"Code", 28, 600, &"foreground", &"display")
	var spaced: FontVariation = UiFonts.of(&"display", 600).duplicate()
	spaced.spacing_glyph = 3
	theme.set_font(&"font", &"Code", spaced)
	_label(theme, &"Lead", 18, 600, &"foreground", &"display")
	_label(theme, &"Problem", TEXT, 600, &"destructive")
	_label(theme, &"OnDanger", TEXT, 400, &"white")
	_label(theme, &"OnDangerLarge", TEXT_LARGE, 700, &"white")
	_label(theme, &"OnPrimary", TEXT, 500, &"primary-foreground")
	_label(theme, &"OnPrimaryLarge", TITLE_SMALL, 700, &"primary-foreground", &"display")
	# Those of what's seen on top of the world are as large as the player wants
	var scaled := roundi(TEXT * Ui.text_scale)
	_label(theme, &"OnTag", scaled, 700, &"tag-foreground")
	_label(theme, &"Said", scaled, 600, &"card-foreground")
	_label(theme, &"SaidWarning", scaled, 600, &"white")
	_label(theme, &"SaidName", scaled, 800, &"foreground")
	_label(theme, &"SaidTitle", roundi(TEXT_SMALL * Ui.text_scale), 600, &"foreground")
	theme.set_type_variation(&"Chat", &"RichTextLabel")
	theme.set_type_variation(&"Note", &"RichTextLabel")
	for part: StringName in [&"normal_font_size", &"bold_font_size"]: theme.set_font_size(part, &"Note", roundi(TEXT_SMALL * Ui.text_scale))
	for part: Array in [[&"normal_font", 400], [&"bold_font", 700]]: theme.set_font(part[0], &"RichTextLabel", UiFonts.of(&"sans", part[1]))
	for part: StringName in [&"normal_font_size", &"bold_font_size"]:
		theme.set_font_size(part, &"RichTextLabel", TEXT)
		theme.set_font_size(part, &"Chat", scaled)
	theme.set_type_variation(&"MutedText", &"RichTextLabel")
	theme.set_color(&"default_color", &"MutedText", Ui.color(&"muted-foreground"))
	theme.set_color(&"default_color", &"RichTextLabel", Ui.color(&"foreground"))
	theme.set_color(&"default_color", &"Chat", Ui.color(&"foreground"))

# A kind of button: its colors as names, or as [name, alpha]
static func _button(theme: Theme, name: StringName, back: Variant, hover: Variant, ink: StringName, more := {}) -> void:
	theme.set_type_variation(name, &"Button")
	var radius: int = more.get(&"radius", RADIUS)
	# The narrowest phones hardly have room for an icon and words on each of two next to each other
	var room: Vector4 = more.get(&"room", sides(5 if Rows.is_tight() else 10 if Ui.is_small() else 16, 6))
	var line: Variant = more.get(&"line")
	var look := func(color: Variant) -> StyleBox:
		if color == null and not line and not more.has(&"shadow"): return _nothing(room)
		var style := box(_paint(color), radius, room)
		if line: lined(style, _paint(line))
		if more.has(&"shadow"): shaded(style, more.shadow, more.shadow / 3.0)
		return style
	theme.set_stylebox(&"normal", name, look.call(back))
	# Fingers don't hover, and what was tapped last would stay like it
	var hovers := Ui.device != &"touch"
	theme.set_stylebox(&"hover", name, look.call(hover if hovers else back))
	theme.set_stylebox(&"pressed", name, look.call(hover))
	theme.set_stylebox(&"hover_pressed", name, look.call(hover))
	theme.set_stylebox(&"disabled", name, look.call(back))
	theme.set_stylebox(&"focus", name, _ring(radius, _paint(back)))
	var hovered: StringName = more.get(&"hover_ink", ink) if hovers else ink
	for state: StringName in [&"", &"_hover", &"_pressed", &"_focus", &"_hover_pressed", &"_disabled"]:
		var color := Ui.color(hovered if state == &"_hover" else ink, more.get(&"off", 1.0) if state == &"_disabled" else 1.0)
		theme.set_color(StringName("font%s_color" % state), name, color)
		theme.set_color(StringName("icon%s_color" % (state if state else &"_normal")), name, color)
	theme.set_font(&"font", name, UiFonts.of(more.get(&"family", &"sans"), more.get(&"weight", 700)))
	theme.set_font_size(&"font_size", name, more.get(&"size", TEXT))
	theme.set_constant(&"h_separation", name, more.get(&"gap", 4 if Rows.is_tight() else 8))
	theme.set_constant(&"icon_max_width", name, more.get(&"icon", 16))

static func _paint(color: Variant) -> Color:
	if color == null: return Color.TRANSPARENT
	return Ui.color(color[0], color[1]) if color is Array else Ui.color(color)

# Only the room: a box without a color would still be drawn, and between others at that, which then can't be drawn at once
static func _nothing(room: Vector4) -> StyleBoxEmpty:
	var style := StyleBoxEmpty.new()
	style.content_margin_left = room.x
	style.content_margin_top = room.y
	style.content_margin_right = room.z
	style.content_margin_bottom = room.w
	return style

# How far the line goes around what has the focus, and how much is between the two where it's hard to tell from the button itself
const RING := 3
const RING_GAP := 2
# From where on two colors are easy to tell apart next to each other
const CLEAR := 2.2

# Around what the keys or the controller are at
static func _ring(radius: int, back := Color.TRANSPARENT) -> StyleBox:
	var ring := _frame(radius + RING, Ui.color(&"ring"), RING)
	ring.set_expand_margin_all(RING)
	return ring if contrast(Ui.color(&"background").blend(back), Ui.color(&"ring")) >= CLEAR else FocusRing.of(ring, _frame(radius, Ui.color(&"background"), RING_GAP))

static func _frame(radius: int, color: Color, width: int) -> StyleBoxFlat:
	var frame := box(Color.TRANSPARENT, radius)
	frame.draw_center = false
	return lined(frame, color, width)

# How far apart two colors are in light and dark, from 1 on
static func contrast(one: Color, other: Color) -> float:
	const HAZE := 0.05
	var light := one.srgb_to_linear().get_luminance() + HAZE
	var dark := other.srgb_to_linear().get_luminance() + HAZE
	return maxf(light, dark) / minf(light, dark)

static func _buttons(theme: Theme) -> void:
	_button(theme, &"Primary", &"primary", [&"primary", 0.9], &"primary-foreground")
	_button(theme, &"Danger", &"destructive-fill", [&"destructive-fill", 0.9], &"white")
	_button(theme, &"Outline", &"background", &"accent", &"foreground", { &"line": &"border" })
	_button(theme, &"CampButton", &"background", &"accent", &"foreground", { &"line": &"border", &"room": sides(12, 8) })
	# The one they are at
	_button(theme, &"CampHere", &"muted", &"muted", &"foreground", { &"line": &"border", &"room": sides(12, 8) })
	_button(theme, &"CampMap", &"background", &"accent", &"foreground", { &"line": &"border", &"room": sides(9, 8) })
	_button(theme, &"Ghost", null, &"accent", &"foreground")
	_button(theme, &"Main", &"primary", [&"primary", 0.9], &"primary-foreground", { &"radius": RADIUS_LARGE })
	_button(theme, &"Entry", &"muted", &"accent", &"foreground", { &"radius": RADIUS_LARGE, &"room": sides(8 if Ui.is_tiny() else 10 if Ui.is_small() else 12, 4) })
	_button(theme, &"FooterEntry", null, &"accent", &"foreground", { &"radius": RADIUS_LARGE, &"room": sides(8 if Ui.is_tiny() else 10 if Ui.is_small() else 12, 6) })
	_button(theme, &"BackButton", null, &"accent", &"foreground", { &"radius": ROUND, &"room": sides(8, 8) })
	_button(theme, &"IconButton", null, &"accent", &"muted-foreground", { &"radius": ROUND, &"room": sides(8, 8), &"hover_ink": &"foreground" })
	# Words to pick one from, inside of a track or next to each other
	_button(theme, &"Option", null, &"accent", &"foreground", { &"radius": RADIUS, &"room": sides(2, 3), &"weight": 600, &"size": TEXT_SMALL if Rows.is_tight() else TEXT })
	_button(theme, &"OptionOn", &"primary", &"primary", &"primary-foreground", { &"radius": RADIUS, &"room": sides(2, 3), &"weight": 600, &"size": TEXT_SMALL if Rows.is_tight() else TEXT })
	for how: Array in [["", TEXT], ["Small", TEXT_SMALL]]:
		_button(theme, StringName("Choice" + how[0]), null, &"accent", &"foreground", { &"room": sides(3, 5), &"line": &"input", &"weight": 600, &"size": how[1] })
		_button(theme, StringName("ChoiceOn" + how[0]), &"primary", &"primary", &"primary-foreground", { &"room": sides(3, 5), &"line": &"primary", &"weight": 600, &"size": how[1] })
	# Lighter than what's around it, also in the dark
	var picked: Variant = [&"input", 0.3] if Ui.is_dark else &"background"
	var line := &"input" if Ui.is_dark else &"background"
	_button(theme, &"Tab", null, null, &"muted-foreground", { &"room": sides(6, 4), &"hover_ink": &"foreground" })
	_button(theme, &"TabOn", picked, picked, &"foreground", { &"line": line, &"room": sides(6, 4), &"shadow": 2 })
	_button(theme, &"TabSmall", null, null, &"muted-foreground", { &"room": sides(1, 4), &"hover_ink": &"foreground", &"size": TEXT_SMALL })
	_button(theme, &"TabOnSmall", picked, picked, &"foreground", { &"line": line, &"room": sides(1, 4), &"shadow": 2, &"size": TEXT_SMALL })
	_button(theme, &"RoundPick", null, null, &"foreground", { &"radius": ROUND, &"room": Vector4.ZERO })
	_button(theme, &"SmallRound", &"card", &"accent", &"foreground", { &"radius": ROUND, &"room": sides(4, 4), &"line": &"input", &"icon": 14 })
	_button(theme, &"Kind", null, &"accent", &"muted-foreground", { &"room": sides(10, 5), &"line": &"border", &"weight": 600 })
	_button(theme, &"KindOn", &"muted", &"accent", &"foreground", { &"room": sides(10, 5), &"line": &"border", &"weight": 600 })
	# On top of the world
	_button(theme, &"Round", &"card", &"accent", &"card-foreground", { &"radius": ROUND, &"room": sides(10, 10), &"shadow": 5 })
	_button(theme, &"RoundPlain", &"card", &"accent", &"card-foreground", { &"radius": ROUND, &"room": sides(10, 10), &"shadow": 5, &"off": 0.4 })
	_button(theme, &"RoundOn", &"primary", [&"primary", 0.9], &"primary-foreground", { &"radius": ROUND, &"room": sides(10, 10), &"shadow": 5 })
	# What to press is at the start of it: a square in a round end needs some more room
	_button(theme, &"Pill", &"card", &"accent", &"card-foreground", { &"radius": ROUND, &"room": Vector4(10, 6, 14, 6), &"shadow": 5 })
	_button(theme, &"RoundWords", &"card", &"accent", &"card-foreground", { &"radius": ROUND, &"room": sides(12, 6), &"shadow": 5 })
	_button(theme, &"RoundLit", &"card", &"accent", &"primary", { &"radius": ROUND, &"room": sides(10, 10), &"shadow": 5 })
	_button(theme, &"PillPlain", &"card", &"accent", &"card-foreground", { &"radius": ROUND, &"room": sides(14, 6), &"shadow": 5 })
	_button(theme, &"PillOn", &"primary", [&"primary", 0.9], &"primary-foreground", { &"radius": ROUND, &"room": Vector4(10, 6, 14, 6), &"shadow": 5 })
	_button(theme, &"PillOnPlain", &"primary", [&"primary", 0.9], &"primary-foreground", { &"radius": ROUND, &"room": sides(14, 6), &"shadow": 5 })
	_button(theme, &"Thumb", [&"card", 0.8], [&"card", 0.8], &"card-foreground", { &"radius": ROUND, &"room": sides(10, 10), &"icon": 30, &"shadow": 5 })
	# A key at the start of it is as far from every side
	for how: Array in [["", sides(8, 4)], ["Key", Vector4(4, 4, 8, 4)]]:
		_button(theme, StringName("Soft" + how[0]), &"muted", &"accent", &"foreground", { &"room": how[1] })
		_button(theme, StringName("SoftOn" + how[0]), &"primary", [&"primary", 0.9], &"primary-foreground", { &"room": how[1] })
		_button(theme, StringName("SoftDanger" + how[0]), &"destructive-fill", [&"destructive-fill", 0.9], &"white", { &"room": how[1] })
	# In a list that opens
	_button(theme, &"Item", null, &"accent", &"foreground", { &"radius": RADIUS_SMALL, &"room": sides(8, 6), &"weight": 600 })
	_button(theme, &"Suggestion", null, &"muted", &"foreground", { &"radius": IN_CHAT, &"room": sides(Suggestions.SIDES, Suggestions.ROOM), &"weight": 600 })
	_button(theme, &"SuggestionOn", &"accent", &"accent", &"foreground", { &"radius": IN_CHAT, &"room": sides(Suggestions.SIDES, Suggestions.ROOM), &"weight": 600 })
	_button(theme, &"ItemOn", &"accent", &"accent", &"foreground", { &"radius": RADIUS_SMALL, &"room": sides(8, 6), &"weight": 600 })
	_button(theme, &"Send", &"primary", [&"primary", 0.9], &"primary-foreground", { &"radius": ROUND, &"room": sides(8, 8) })
	_button(theme, &"SwitchRow", null, null, &"foreground", { &"radius": RADIUS_PANEL, &"room": sides(Rows.side(), 14) })
	_button(theme, &"Link", null, null, &"primary", { &"room": sides(0, 2) })

static func _panel(theme: Theme, name: StringName, style: StyleBox) -> void:
	theme.set_type_variation(name, &"PanelContainer")
	theme.set_stylebox(&"panel", name, style)

static func _panels(theme: Theme) -> void:
	theme.set_stylebox(&"panel", &"PanelContainer", StyleBoxEmpty.new())
	var card := func(radius: int, room: float) -> StyleBoxFlat: return lined(box(Ui.color(&"card"), radius, sides(room, room)), Ui.color(&"border"))
	var is_small := Ui.is_small()
	_panel(theme, &"Menu", shaded(card.call(RADIUS_PANEL, 12 if Ui.is_tiny() else 16 if is_small else 24), 18, 12))
	_panel(theme, &"MenuHome", shaded(card.call(RADIUS_PANEL, 16 if is_small else 20 if Ui.is_short() else 24), 18, 12))
	# Phones have no room to waste around what's on a page
	_panel(theme, &"MenuPage", shaded(card.call(RADIUS_PANEL, 12 if is_small else 24), 18, 12))
	_panel(theme, &"Popover", shaded(card.call(RADIUS, POPOVER_ROOM), 8, 4))
	# Settings or players, one below the other
	_panel(theme, &"Group", lined(box(Color.TRANSPARENT, RADIUS_PANEL, Vector4.ONE), Ui.color(&"border")))
	_panel(theme, &"Track", box(Ui.color(&"muted"), RADIUS_LARGE, sides(4, 4)))
	_panel(theme, &"MutedBox", box(Ui.color(&"muted"), RADIUS_LARGE, sides(12, 10)))
	_panel(theme, &"Dot", box(Ui.color(&"primary"), ROUND))
	_panel(theme, &"Alert", box(Ui.color(&"destructive", 0.12), RADIUS_LARGE, sides(12, 10)))
	# For what nobody should do by accident
	_panel(theme, &"DangerMenu", shaded(lined(card.call(RADIUS_PANEL, 12 if Ui.is_tiny() else 16 if is_small else 24), Ui.color(&"destructive-fill"), 4), 18, 12))
	_panel(theme, &"DangerBox", box(Ui.color(&"destructive-fill"), RADIUS_LARGE, sides(16, 14)))
	for on in KeyCap.COLORS: _panel(theme, StringName("KeyCap" + on), box(Ui.color(KeyCap.COLORS[on][0]), RADIUS_SMALL, sides(6, 1)))
	_panel(theme, &"Tag", box(Ui.color(&"tag", 0.75), ROUND, sides(10, 3)))
	_panel(theme, &"Bubble", shaded(box(Ui.color(&"card"), RADIUS_PANEL, sides(16, 8)), 4, 2))
	_panel(theme, &"BubbleWhisper", shaded(box(Ui.color(&"whisper"), RADIUS_PANEL, sides(16, 8)), 4, 2))
	_panel(theme, &"BubbleParty", shaded(box(Ui.color(&"party"), RADIUS_PANEL, sides(16, 8)), 4, 2))
	_panel(theme, &"BubbleWarning", shaded(box(Ui.color(&"destructive-fill"), RADIUS_PANEL, sides(16, 8)), 4, 2))
	_panel(theme, &"BubbleNote", box(Ui.color(&"tag", 0.75), RADIUS_PANEL, sides(16, 8)))
	_panel(theme, &"Sign", shaded(box(Ui.color(&"card"), ROUND, sides(16, 8)), 5, 2))
	_panel(theme, &"Hint", shaded(box(Ui.color(&"card"), ROUND, Vector4(10, 6, 16, 6)), 5, 2))
	_panel(theme, &"Table", shaded(box(Ui.color(&"card"), 16, sides(12, 12)), 5, 2))
	_panel(theme, &"Numbers", shaded(box(Ui.color(&"card", 0.9), RADIUS_PANEL, sides(14, 10)), 5, 2))
	_panel(theme, &"List", shaded(card.call(RADIUS_PANEL, 0), 12, 6))
	_panel(theme, &"TagSnug", box(Ui.color(&"tag", 0.75), ROUND, Vector4(10, 2, 2, 2)))
	_panel(theme, &"TagTiny", box(Ui.color(&"tag", 0.75), ROUND, sides(2, 2)))
	_panel(theme, &"News", lined(box(Ui.color(&"muted"), RADIUS_LARGE, sides(12, 7)), Ui.color(&"primary"), 2))
	_panel(theme, &"SaidParty", box(Ui.color(&"party"), RADIUS_LARGE, sides(8, 8)))
	_panel(theme, &"SaidWhisper", box(Ui.color(&"whisper"), RADIUS_LARGE, sides(8, 8)))
	_panel(theme, &"ChatPanel", shaded(card.call(RADIUS_PANEL, 0), 18, 12))
	var form := box(Ui.color(&"muted"), 0, sides(CHAT_ROOM, CHAT_ROOM))
	for corner: Corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT] if Ui.device == &"touch" else [CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]: form.set_corner_radius(corner, RADIUS_PANEL)
	form.set_border_width(SIDE_BOTTOM if Ui.device == &"touch" else SIDE_TOP, 1)
	form.border_color = Ui.color(&"border")
	_panel(theme, &"ChatForm", form)
	# Without anything said yet, it fills the panel
	_panel(theme, &"ChatFormAlone", box(Ui.color(&"muted"), RADIUS_PANEL, sides(CHAT_ROOM, CHAT_ROOM)))
	_panel(theme, &"Reader", box(Ui.color(&"accent"), ROUND, Vector4(10, 2, 10, 2)))
	_panel(theme, &"ReaderParty", box(Ui.color(&"party"), ROUND, Vector4(10, 2, 3, 2)))
	_panel(theme, &"ReaderWhisper", box(Ui.color(&"whisper"), ROUND, Vector4(10, 2, 3, 2)))
	theme.set_stylebox(&"separator", &"HSeparator", _line())
	theme.set_constant(&"separation", &"HSeparator", 1)

static func _line() -> StyleBoxLine:
	var line := StyleBoxLine.new()
	line.color = Ui.color(&"border")
	line.thickness = 1
	return line

static func _fields(theme: Theme) -> void:
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		var back := Ui.color(&"input", 0.3) if Ui.is_dark else Color.TRANSPARENT
		theme.set_stylebox(&"normal", type, lined(box(back, RADIUS, sides(12, 6)), Ui.color(&"input")))
		theme.set_stylebox(&"read_only", type, lined(box(back, RADIUS, sides(12, 6)), Ui.color(&"border")))
		theme.set_stylebox(&"focus", type, lined(box(Color.TRANSPARENT, RADIUS, sides(12, 6)), Ui.color(&"ring"), 2))
		theme.set_color(&"font_color", type, Ui.color(&"foreground"))
		theme.set_color(&"font_placeholder_color", type, Ui.color(&"muted-foreground"))
		theme.set_color(&"caret_color", type, Ui.color(&"foreground"))
		theme.set_color(&"selection_color", type, Ui.color(&"primary", 0.35))
		theme.set_font_size(&"font_size", type, TEXT_LARGE if Ui.is_coarse else TEXT)
	theme.set_type_variation(&"ChatField", &"LineEdit")
	for state: StringName in [&"normal", &"focus", &"read_only"]: theme.set_stylebox(state, &"ChatField", box(Color.TRANSPARENT, 0, sides(4, 4)))
	# With the focus, while nothing is typed: see UiField
	theme.set_stylebox(&"waits", &"ChatField", _ring(IN_CHAT))
	# The switch
	for state: Array in [[&"checked", true], [&"unchecked", false], [&"checked_disabled", true], [&"unchecked_disabled", false]]:
		theme.set_icon(state[0], &"CheckButton", switch_picture(state[1]))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]: theme.set_stylebox(state, &"CheckButton", StyleBoxEmpty.new())
	theme.set_stylebox(&"focus", &"CheckButton", _ring(RADIUS))
	# The slider
	var track := box(Ui.color(&"input"), 4, sides(0, 4))
	var filled := box(Ui.color(&"primary"), 4, sides(0, 4))
	# As far as the knob gets, which has room for its glow around it
	for part: StyleBoxFlat in [track, filled]: for side in [SIDE_LEFT, SIDE_RIGHT]: part.set_expand_margin(side, -THUMB_GLOW)
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", filled)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	theme.set_stylebox(&"focus", &"HSlider", _ring(RADIUS))
	for name: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]: theme.set_icon(name, &"HSlider", _thumb(name == &"grabber_highlight"))
	theme.set_stylebox(&"background", &"ProgressBar", box(Ui.color(&"muted"), 4))
	theme.set_stylebox(&"fill", &"ProgressBar", box(Ui.color(&"primary"), 4, sides(0, 4)))

static func _svg(width: float, height: float, inner: String) -> DPITexture:
	return DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%s' height='%s'>%s</svg>" % [width, height, inner])

static func _hex(color: StringName) -> String: return "#" + Ui.color(color).to_html(false)

static func switch_picture(is_on: bool) -> DPITexture:
	var key := [is_on, Ui.is_dark]
	if not _switches.has(key): _switches[key] = _make_switch(is_on)
	return _switches[key]

static var _switches := {}

static func _make_switch(is_on: bool) -> DPITexture:
	var thumb := _hex(&"primary-foreground" if is_on and Ui.is_dark else &"foreground" if Ui.is_dark else &"background")
	return _svg(32, 18, "<rect width='32' height='18' rx='9' fill='%s'/><circle cx='%d' cy='9' r='8' fill='%s'/>" % [_hex(&"primary" if is_on else &"input"), 23 if is_on else 9, thumb])

# How much further than the knob of a slider its glow gets, in pixels
const THUMB_GLOW := 3

static func _thumb(is_lit: bool) -> DPITexture:
	var glow := "<circle cx='13' cy='13' r='13' fill='%s' fill-opacity='0.5'/>" % _hex(&"ring") if is_lit else ""
	return _svg(26, 26, glow + "<circle cx='13' cy='13' r='9' fill='%s' stroke='%s' stroke-width='2'/>" % [_hex(&"background"), _hex(&"primary")])

static func _scrolls(theme: Theme) -> void:
	# Thin and away from the edge, though there's more of it to take hold of. It ends before round corners begin.
	const THIN := 3
	const FROM_EDGE := 2
	const FROM_CORNER := 16
	theme.set_stylebox(&"scroll", &"VScrollBar", box(Color.TRANSPARENT, 0, Vector4(UiScroll.WIDTH / 2, FROM_CORNER, UiScroll.WIDTH / 2, FROM_CORNER)))
	for state: Array in [[&"grabber", &"input"], [&"grabber_highlight", &"muted-foreground"], [&"grabber_pressed", &"muted-foreground"]]:
		var grabber := box(Ui.color(state[1]), THIN, sides(THIN, THIN))
		grabber.expand_margin_right = -FROM_EDGE
		grabber.expand_margin_left = FROM_EDGE + THIN - UiScroll.WIDTH
		theme.set_stylebox(state[0], &"VScrollBar", grabber)
	theme.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox(&"panel", &"TooltipPanel", box(Ui.color(&"tag"), RADIUS_SMALL, sides(8, 4)))
	theme.set_color(&"font_color", &"TooltipLabel", Ui.color(&"tag-foreground"))
	theme.set_font_size(&"font_size", &"TooltipLabel", TEXT_SMALL)
