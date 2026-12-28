class_name UiFonts
# Pawfire's two fonts in any weight. The browser splits them by alphabet, so the others are what's looked in next.

const FOLDER := "res://made/ui/fonts/"
const FILES := {
	&"sans": ["nunito-latin", "nunito-latin-ext", "nunito-cyrillic", "nunito-cyrillic-ext", "nunito-vietnamese"],
	&"display": ["fredoka-latin", "fredoka-latin-ext"],
}
# How far they go above and below the line they're written on, next to their size. Godot's are for all alphabets together.
const HEIGHTS := { &"sans": Vector2(1.011, 0.353), &"display": Vector2(0.974, 0.236) }

# How far italic letters lean: neither font has any of its own
const LEANS := 0.2

static var _made: Dictionary[String, FontVariation] = {}

static func of(family: StringName, weight: int, is_tabular := false, is_italic := false) -> FontVariation:
	var key := "%s %d %s %s" % [family, weight, is_tabular, is_italic]
	if key in _made: return _made[key]
	var font := _variation(FILES[family][0], weight, is_tabular)
	var others: Array[Font] = []
	for file: String in FILES[family].slice(1): others.append(_variation(file, weight, is_tabular))
	if family == &"display": others.append(_variation(FILES[&"sans"][0], weight, is_tabular))
	if is_italic: for one: FontVariation in others + [font]: one.variation_transform = Transform2D(Vector2(1, LEANS), Vector2(0, 1), Vector2.ZERO)
	font.fallbacks = others
	_made[key] = font
	return font

static func _variation(file: String, weight: int, is_tabular: bool) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load(FOLDER + file + ".woff2")
	font.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): weight }
	if is_tabular: font.opentype_features = { TextServerManager.get_primary_interface().name_to_tag("tnum"): 1 }
	return font
