class_name ChatLinesView
# How the lines of the chat look, see ChatLines: in the panel while it's open, and on top of the world while it's closed

const NAMES: Array[StringName] = [&"name-orange", &"name-green", &"name-violet", &"name-blue", &"name-pink"]
const FACE := 32.0
# Next to a line that only tells about someone
const FACE_SMALL := 20.0
const GAP := 6
# Bubbles that are less than this apart in width end at about the same place, in pixels: as much as a round corner takes
const ALIKE := 20.0
# How much of a message there is in its bubble
const MOST_LINES := 3
# What only some can read. The icons are those of the text field, as not everyone sees the colors apart.
const CIRCLES := {
	party = { icon = &"headset", ink = &"party-foreground", panel = &"SaidParty", bubble = &"BubbleParty", ring = &"party" },
	whisper = { icon = &"lock", ink = &"whisper-foreground", panel = &"SaidWhisper", bubble = &"BubbleWhisper", ring = &"whisper" },
}
const ICONS := { joined = &"log-in", left = &"log-out", error = &"triangle-exclamation-point", dice = &"dices", coin = &"coins" }

# Always the same one for a name
static func color_of(name: String) -> StringName:
	var hashed := 0x811c9dc5
	for i in name.length(): hashed = ((hashed ^ name.unicode_at(i)) * 0x01000193) & 0xffffffff
	return NAMES[(hashed >> 8) % NAMES.size()]

static func escaped(text: String) -> String: return text.replace("[", "[lb]")

static func words_of(parts: Array) -> String:
	var words := ""
	for part: Dictionary in parts: words += "[b]%s[/b]" % escaped(part.text) if part.mention else escaped(part.text)
	return words

# The words of a message. What someone does begins with their name, in its color.
static func _code_of(line: Dictionary, parts: Array) -> String:
	if line.tone != "action": return words_of(parts)
	return "[color=#%s]%s[/color]%s" % [Ui.color(color_of(line.from.name)).to_html(false), words_of(parts.slice(0, 1)), words_of(parts.slice(1))]

# Text with names in it, up to `width` wide, and no wider than it needs to be if `is_snug`
static func rich(code: String, plain: String, width: float, kind: StringName, is_snug := true, set_on := {}) -> Dictionary:
	var size := roundi((UiTheme.TEXT_SMALL if kind == &"Note" else UiTheme.TEXT) * Ui.text_scale)
	return H.of(RichTextLabel, {
		&"bbcode_enabled": true, &"fit_content": true, &"scroll_active": false, &"text": code if is_snug else EvenLines.kept(code), &"theme_type_variation": kind, &"mouse_filter": Control.MOUSE_FILTER_IGNORE,
		&"custom_minimum_size": Vector2(_snug(plain, width, size) if is_snug else 0.0, 0), &"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN if is_snug else H.FILL,
	}.merged(set_on, true))

# As wide as text that breaks before `width` has to be, for all of its lines to be about as long
static func _snug(plain: String, width: float, size: int) -> float:
	var font := UiFonts.of(&"sans", 700)
	var lines_at := func(wide: float) -> int: return roundi(font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, wide, size).y / font.get_height(size))
	var wide := EvenLines.narrowest(width, lines_at)
	return minf(ceilf(font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, wide, size).x) + 2, width)

static func _plain(parts: Array) -> String:
	var words := ""
	for part: Dictionary in parts: words += part.text
	return words

# Who wrote it, and who else can read it if not everyone can
static func _name(line: Dictionary) -> Dictionary:
	var circle: Dictionary = CIRCLES.get(line.tone, {})
	return H.row([
		H.label(line.from.name, &"SaidName", { &"theme_override_colors/font_color": Ui.color(color_of(line.from.name)) }),
		H.icon(circle.icon, 14, circle.ink) if circle else null,
		H.label(line.title, &"SaidTitle", { &"theme_override_colors/font_color": Ui.color(circle.ink) }) if circle else null,
	], 5)

static func _note_icon(line: Dictionary, ink: StringName) -> Variant: return H.icon(ICONS[line.tone], 14, ink) if ICONS.has(line.tone) else null

# --- In the panel, `width` wide

static func in_panel(group: Dictionary, width: float) -> Dictionary:
	var first: Dictionary = group.lines[0]
	if not first.from: return H.keyed(group.key, _panel_note(first, width))
	var circle: Dictionary = CIRCLES.get(first.tone, {})
	var said := H.row([
		LookPicture.of(first.from.look, FACE).merged({ &"key": &"face" }),
		H.column([_name(first) if first.tone != "action" else null, group.lines.map(func(line: Dictionary) -> Dictionary: return H.keyed(line.key, rich(_code_of(line, line.parts), "", width, &"Chat", false)))], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE if first.tone == "action" else H.FILL }),
	], 10)
	said.children[0][&"set"][&"size_flags_vertical"] = 0
	return H.keyed(group.key, H.panel(circle.panel, said) if circle else H.room(Vector4(8, 0, 8, 0), said))

static func _panel_note(line: Dictionary, width: float) -> Dictionary:
	var is_news: bool = line.tone == "news"
	var ink := &"destructive" if line.tone == "error" else &"muted-foreground"
	var set_on := { &"theme_override_colors/default_color": Ui.color(&"foreground" if is_news else ink), &"size_flags_horizontal": Control.SIZE_SHRINK_CENTER }
	var look: Variant = line.who.get("look")
	var beside := (20.0 if ICONS.has(line.tone) else 0.0) + (FACE_SMALL + GAP if look else 0.0)
	var words := H.row([LookPicture.of(look, FACE_SMALL) if look else null, _note_icon(line, ink), rich(words_of(line.parts), _plain(line.parts), width - beside, &"Note", true, set_on)], 6, { &"alignment": BoxContainer.ALIGNMENT_BEGIN if line.title else BoxContainer.ALIGNMENT_CENTER })
	var all := H.column([H.label(line.title, &"Bold") if line.title else null, words], -2 if line.title else 0)
	return H.panel(&"News", all) if is_news else H.room(Vector4(8, 0, 8, 0), all)

# --- On top of the world, up to `width` wide. The bubbles of one person are next to their face.

static func in_world(group: Dictionary, width: float) -> Dictionary:
	var first: Dictionary = group.lines[0]
	var is_top := Ui.device == &"touch"
	if not first.from:
		var ink: StringName = { error = &"white", news = &"foreground" }.get(first.tone, &"tag-foreground")
		var note := H.row([_note_icon(first, ink), rich(words_of(first.parts), _plain(first.parts), width - FACE - GAP - 32 - (20 if ICONS.has(first.tone) else 0), &"Note", true, { &"theme_override_colors/default_color": Ui.color(ink) })], 6)
		return H.keyed(group.key, H.row([
			LookPicture.of(first.who.look, FACE, &"card") if first.who else H.of(Control, { &"custom_minimum_size": Vector2(FACE, 0) }),
			H.panel({ error = &"BubbleWarning", news = &"News" }.get(first.tone, &"BubbleNote"), H.column([H.label(first.title, &"Bold", { &"theme_override_colors/font_color": Ui.color(ink) }) if first.title else null, note], 0)),
		], GAP))
	# Of the same color as the bubble next to it
	var face := LookPicture.of(first.from.look, FACE, CIRCLES[first.tone].ring if CIRCLES.has(first.tone) else &"card")
	face[&"set"][&"size_flags_vertical"] = 0 if is_top else Control.SIZE_SHRINK_END
	return H.keyed(group.key, H.row([
		face,
		H.column(_bubbles(group.lines, width - FACE - GAP - 32), 2),
	], GAP))

# They point to the face, and are joined on that side. On the other side they are wherever both reach (joined.ts).
static func _bubbles(lines: Array, width: float) -> Array:
	var widths := lines.map(func(line: Dictionary) -> float:
		var wide := _snug(_plain(line.parts), width, roundi(UiTheme.TEXT * Ui.text_scale))
		if line == lines[0] and line.tone != "action": wide = maxf(wide, _wide(line.from.name, UiTheme.TEXT) + (_wide(line.title, UiTheme.TEXT_SMALL) + 24 if CIRCLES.has(line.tone) else 0.0))
		return minf(wide, width))
	var reaches := func(i: int, other: int) -> bool: return other >= 0 and other < widths.size() and widths[other] > widths[i] - ALIKE
	var is_top := Ui.device == &"touch"
	var last := lines.size() - 1
	return range(lines.size()).map(func(i: int) -> Dictionary:
		var line: Dictionary = lines[i]
		var kind: StringName = CIRCLES[line.tone].bubble if CIRCLES.has(line.tone) else &"Bubble"
		# Top left, top right, bottom right, bottom left
		var are_joined := [i > 0 or is_top, reaches.call(i, i - 1), reaches.call(i, i + 1), not is_top or last > 0]
		var parts := _short(line.parts, width)
		var inner := [_name(line) if i == 0 and line.tone != "action" else null, rich(_code_of(line, parts), _plain(parts), width, &"Chat")]
		return H.keyed(line.key, H.of(FadesOut, { &"at": line.at + ChatBox.STAYS, &"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN }, H.panel(kind, H.column(inner, 0), { &"theme_override_styles/panel": _shape(kind, are_joined) }))))

static func _wide(text: String, size: float) -> float: return UiFonts.of(&"sans", 700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size)).x

# The box of a kind of bubble, with small corners where it's joined
static var _shapes := {}
static func _shape(kind: StringName, are_joined: Array) -> StyleBoxFlat:
	var by := [Ui.root.theme, kind, are_joined]
	if not _shapes.has(by):
		var box: StyleBoxFlat = Ui.root.theme.get_stylebox(&"panel", kind).duplicate()
		for corner in 4: if are_joined[corner]: box.set_corner_radius(corner, UiTheme.RADIUS_SMALL)
		_shapes[by] = box
	return _shapes[by]

# No more of it than a few lines, as it's in the way of the world. All of it is in the panel.
static func _short(parts: Array, width: float) -> Array:
	var size := roundi(UiTheme.TEXT * Ui.text_scale)
	var font := UiFonts.of(&"sans", 700)
	var most := font.get_height(size) * (MOST_LINES + 0.5)
	var fits := func(text: String) -> bool: return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y <= most
	var words := _plain(parts)
	if fits.call(words): return parts
	var from := 0
	var to := words.length()
	while to - from > 1:
		@warning_ignore("integer_division") var middle := (from + to) / 2
		if fits.call(words.left(middle) + "..."): from = middle
		else: to = middle
	return cut(parts, from)

# The first `length` letters of it, where names stay names
static func cut(parts: Array, length: int) -> Array:
	var kept := []
	for part: Dictionary in parts:
		if length <= 0: break
		kept.append(part.merged({ text = part.text.left(length) }, true))
		length -= part.text.length()
	if kept: kept[-1].text = kept[-1].text.strip_edges(false)
	return kept + [{ text = "...", mention = false }]
