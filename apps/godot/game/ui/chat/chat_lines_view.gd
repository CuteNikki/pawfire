class_name ChatLinesView
# How the lines of the chat look, see ChatLines: in the panel while it's open, and on top of the world while it's closed

const NAMES: Array[StringName] = [&"name-orange", &"name-green", &"name-violet", &"name-blue", &"name-pink"]
const FACE := 32.0
const GAP := 6
# What only some can read. The icons are those of the text field, as not everyone sees the colors apart.
const CIRCLES := {
	party = { icon = &"headset", ink = &"party-foreground", panel = &"SaidParty", bubble = &"BubbleParty" },
	whisper = { icon = &"lock", ink = &"whisper-foreground", panel = &"SaidWhisper", bubble = &"BubbleWhisper" },
}
const ICONS := { joined = &"log-in", left = &"log-out", error = &"triangle-exclamation-point" }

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

# Text with names in it, up to `width` wide, and no wider than it needs to be if `is_snug`
static func rich(code: String, plain: String, width: float, kind: StringName, is_snug := true, set_on := {}) -> Dictionary:
	var size := roundi((UiTheme.TEXT_SMALL if kind == &"Note" else UiTheme.TEXT) * Ui.text_scale)
	var needed := UiFonts.of(&"sans", 700).get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, width, size).x
	return H.of(RichTextLabel, {
		&"bbcode_enabled": true, &"fit_content": true, &"scroll_active": false, &"text": code, &"theme_type_variation": kind, &"mouse_filter": Control.MOUSE_FILTER_IGNORE,
		&"custom_minimum_size": Vector2(minf(ceilf(needed) + 2, width) if is_snug else 0.0, 0), &"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN if is_snug else H.FILL,
	}.merged(set_on, true))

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
		H.column([_name(first), group.lines.map(func(line: Dictionary) -> Dictionary: return H.keyed(line.key, rich(words_of(line.parts), "", width, &"Chat", false)))], 0, { &"size_flags_horizontal": H.FILL }),
	], 10)
	said.children[0][&"set"][&"size_flags_vertical"] = 0
	return H.keyed(group.key, H.panel(circle.panel, said) if circle else H.room(Vector4(8, 0, 8, 0), said))

static func _panel_note(line: Dictionary, width: float) -> Dictionary:
	var is_news: bool = line.tone == "news"
	var ink := &"destructive" if line.tone == "error" else &"muted-foreground"
	var set_on := { &"theme_override_colors/default_color": Ui.color(&"foreground" if is_news else ink), &"size_flags_horizontal": Control.SIZE_SHRINK_CENTER }
	var words := H.row([_note_icon(line, ink), rich(words_of(line.parts), _plain(line.parts), width - 60, &"Note", true, set_on)], 6, { &"alignment": BoxContainer.ALIGNMENT_BEGIN if line.title else BoxContainer.ALIGNMENT_CENTER })
	var all := H.column([H.label(line.title, &"Bold") if line.title else null, words], 0)
	return H.panel(&"News", all) if is_news else H.room(Vector4(8, 0, 8, 0), all)

# --- On top of the world, up to `width` wide. The bubbles of one person are next to their face.

static func in_world(group: Dictionary, width: float) -> Dictionary:
	var first: Dictionary = group.lines[0]
	var is_top := Ui.device == &"touch"
	if not first.from:
		var ink: StringName = { error = &"white", news = &"foreground" }.get(first.tone, &"tag-foreground")
		var note := H.row([_note_icon(first, ink), rich(words_of(first.parts), _plain(first.parts), width - FACE - GAP - 50, &"Note", true, { &"theme_override_colors/default_color": Ui.color(ink) })], 6)
		return H.keyed(group.key, H.row([
			LookPicture.of(first.who.look, FACE) if first.who else H.of(Control, { &"custom_minimum_size": Vector2(FACE, 0) }),
			H.panel({ error = &"BubbleWarning", news = &"News" }.get(first.tone, &"BubbleNote"), H.column([H.label(first.title, &"Bold", { &"theme_override_colors/font_color": Ui.color(ink) }) if first.title else null, note], 0)),
		], GAP))
	var face := LookPicture.of(first.from.look, FACE)
	face[&"set"][&"size_flags_vertical"] = 0 if is_top else Control.SIZE_SHRINK_END
	return H.keyed(group.key, H.row([
		face,
		H.column(group.lines.map(_bubble.bind(first, width - FACE - GAP - 28)), 2),
	], GAP))

static func _bubble(line: Dictionary, first: Dictionary, width: float) -> Dictionary:
	var kind: StringName = CIRCLES[line.tone].bubble if CIRCLES.has(line.tone) else &"Bubble"
	var inner := [_name(line) if line == first else null, rich(words_of(line.parts), _plain(line.parts), width, &"Chat")]
	return H.keyed(line.key, H.panel(kind, H.column(inner, 0), { &"size_flags_horizontal": Control.SIZE_SHRINK_BEGIN }))
