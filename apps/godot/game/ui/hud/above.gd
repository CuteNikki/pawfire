class_name Above
extends UiView
# Something to press at a spot in the world: it's put into one of the slots of AboveWorld, and grows up from there and to both
# sides. The slots aren't in the interface itself, so it brings the theme along.

func _init() -> void: grow_vertical = GROW_DIRECTION_BEGIN

func _follow_look() -> void: theme = Ui.root.theme

func mounted() -> void:
	_follow_look()
	watch_screen()
	watch_settings(&"keys")
	_follow(Ui.root.changed, _follow_look)
	minimum_size_changed.connect(_place)
	_place()

func _place() -> void:
	const WIDEST := 0.9
	size = get_combined_minimum_size().min(Vector2(Ui.size.x * WIDEST, INF))
	position = Vector2(-size.x / 2, -size.y).round()

# What to press for it, and what it does. The key fills that end of it. Those who tap get a finger instead, unless it has an icon
# already: out in the world it would look like a name otherwise.
static func pill(key: Variant, words: String, on_press: Callable, icon := &"", kind := &"Pill") -> Dictionary:
	if not key and not icon: icon = &"pointer"
	var ink := &"primary-foreground" if kind == &"PillOn" else &"card-foreground"
	return H.of(UiButton, { &"theme_type_variation": kind if key else StringName(kind + "Plain"), &"focus_mode": Control.FOCUS_NONE, &"least": Vector2(0, 36), &"accessibility_name": words, &"size_flags_horizontal": H.MIDDLE },
		H.row([key, H.icon(icon, 16, ink) if icon else null, H.label(words, &"Bold", { &"theme_override_colors/font_color": Ui.color(ink) })], 8), { &"pressed": on_press })
