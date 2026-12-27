class_name UiClasses
extends RefCounted
# The names in one string of classes, read once

# What a rule's value is: itself, a length that may be a share of something, one in pixels, or the name of a color
enum { PLAIN, LENGTH, EDGE, COLOR }

static var _read: Dictionary[String, UiClasses] = {}

# What the names go by that aren't always on. Each has a bit in what `style` is asked for.
var conditions: Array[String] = []
# Whether each of them is only about the screen
var _rules: Array[Array] = []
var _styles: Dictionary[int, UiStyle] = {}
var _version := -1
# Whether what's around it decides about it, too
var follows_group := false
var follows_width := false

static func of(text: String) -> UiClasses:
	var found: UiClasses = _read.get(text)
	if found: return found
	found = UiClasses.new(text)
	_read[text] = found
	return found

func _init(text: String) -> void:
	var later: Array[Array] = []
	for word in text.split(" ", false):
		var parts := _split(word)
		var name: String = parts.pop_back()
		var bits := 0
		for condition: String in parts:
			var at := conditions.find(condition)
			if at < 0:
				at = conditions.size()
				conditions.append(condition)
				if condition.begins_with("group-"): follows_group = true
				if condition.begins_with("@"): follows_width = true
			bits |= 1 << at
		for rule in _rules_of(name): (later if bits else _rules).append([bits, rule[0], rule[1], rule[2]])
	_rules.append_array(later)

static func _split(word: String) -> Array:
	var parts := []
	var depth := 0
	var start := 0
	for i in word.length():
		match word[i]:
			"[", "(": depth += 1
			"]", ")": depth -= 1
			":" when depth == 0:
				parts.append(word.substr(start, i - start))
				start = i + 1
	parts.append(word.substr(start))
	return parts

func style(bits: int) -> UiStyle:
	if _version != Ui.version:
		_styles.clear()
		_version = Ui.version
	var found: UiStyle = _styles.get(bits)
	if found: return found
	found = UiStyle.new()
	for rule in _rules:
		if rule[0] & bits != rule[0]: continue
		match rule[2]:
			PLAIN: found.set(rule[1], rule[3])
			LENGTH: found.set(rule[1], UiLength.read(rule[3]))
			EDGE: found.set(rule[1], UiLength.read(rule[3]).x)
			COLOR: found.set(rule[1], Ui.color(rule[3][0], rule[3][1]))
	found.seal()
	_styles[bits] = found
	return found

# A number of steps, or a length in brackets, as text for UiLength
static func _length(text: String) -> String:
	if text.begins_with("["): return text.trim_prefix("[").trim_suffix("]")
	match text:
		"px": return "1px"
		"full": return "100%"
		"dvh", "svh": return "100dvh"
	if text in UiStyle.WIDTHS: return "%dpx" % UiStyle.WIDTHS[text]
	if "/" in text:
		var parts := text.split("/")
		return "%f%%" % (100 * float(parts[0]) / float(parts[1]))
	return "%fpx" % (float(text) * Ui.STEP)

static func _pixels(text: String) -> float: return UiLength.read(_length(text)).x

static func _each(names: Array, kind: int, value: Variant) -> Array[Array]:
	var rules: Array[Array] = []
	for name: StringName in names: rules.append([name, kind, value])
	return rules

static func _paint(text: String) -> Array:
	var parts := text.split("/")
	return [StringName(parts[0]), float(parts[1]) / 100 if parts.size() > 1 else 1.0]

static func _is_color(text: String) -> bool: return StringName(text.get_slice("/", 0)) in UiColors.light

const SIMPLE: Dictionary[String, Array] = {
	"hidden": [[&"is_hidden", true]],
	"flex": [[&"is_hidden", false], [&"display", UiStyle.ROW]],
	"inline-flex": [[&"is_hidden", false], [&"display", UiStyle.ROW], [&"width_kind", UiStyle.FIT]],
	"width-natural": [[&"width_kind", UiStyle.NATURAL]],
	"width-fit": [[&"width_kind", UiStyle.FIT]],
	"block": [[&"is_hidden", false], [&"display", UiStyle.COLUMN]],
	"grid": [[&"is_hidden", false], [&"display", UiStyle.GRID]],
	"flex-col": [[&"display", UiStyle.COLUMN]],
	"flex-row": [[&"display", UiStyle.ROW]],
	"flex-col-reverse": [[&"display", UiStyle.COLUMN], [&"is_reversed", true]],
	"flex-row-reverse": [[&"display", UiStyle.ROW], [&"is_reversed", true]],
	"flex-wrap": [[&"wraps", true]],
	"flex-1": [[&"grow", 1.0], [&"shrink", 1.0], [&"basis", Vector2.ZERO]],
	"flex-auto": [[&"grow", 1.0], [&"shrink", 1.0]],
	"grow": [[&"grow", 1.0]],
	"shrink-0": [[&"shrink", 0.0]],
	"static": [[&"position", &"static"]],
	"relative": [[&"position", &"relative"]],
	"absolute": [[&"position", &"absolute"]],
	"fixed": [[&"position", &"fixed"]],
	"overflow-hidden": [[&"is_clipped", true]],
	"overflow-visible": [[&"is_clipped", false], [&"scrolls", false]],
	"overflow-y-auto": [[&"is_clipped", true], [&"scrolls", true]],
	"overflow-x-auto": [[&"is_clipped", true], [&"scrolls_aside", true]],
	"scrollbar-gutter-stable": [[&"keeps_gutter", true]],
	"@container": [[&"is_container", true]],
	"aspect-square": [[&"aspect", 1.0]],
	"place-items-center": [[&"align", UiStyle.CENTER], [&"justify", UiStyle.CENTER]],
	"divide-y": [[&"divides", true]],
	"border-dashed": [[&"is_dashed", true]],
	"invisible": [[&"is_invisible", true]],
	"visible": [[&"is_invisible", false]],
	"cursor-pointer": [[&"cursor", Control.CURSOR_POINTING_HAND]],
	"cursor-default": [[&"cursor", Control.CURSOR_ARROW]],
	"cursor-grab": [[&"cursor", Control.CURSOR_DRAG]],
	"cursor-grabbing": [[&"cursor", Control.CURSOR_CAN_DROP]],
	"cursor-not-allowed": [[&"cursor", Control.CURSOR_FORBIDDEN]],
	"pointer-events-none": [[&"takes_pointer", UiStyle.START]],
	"pointer-events-auto": [[&"takes_pointer", UiStyle.END]],
	"truncate": [[&"is_one_line", true], [&"cuts", 1], [&"is_clipped", true]],
	"whitespace-nowrap": [[&"is_one_line", true]],
	"whitespace-normal": [[&"is_wrapped", true]],
	"wrap-anywhere": [[&"breaks_anywhere", true]],
	"tabular-nums": [[&"is_tabular", true]],
	"tracking-wider": [[&"tracking", 0.05]],
	"underline": [[&"is_underlined", true]],
	"text-balance": [[&"is_balanced", true]],
	"text-pretty": [],
	"text-left": [[&"text_align", HORIZONTAL_ALIGNMENT_LEFT]],
	"text-center": [[&"text_align", HORIZONTAL_ALIGNMENT_CENTER]],
	"text-right": [[&"text_align", HORIZONTAL_ALIGNMENT_RIGHT]],
	"sized-text": [[&"is_scaled", true]],
	"transition": [[&"changes", &"all"]],
	"transition-colors": [[&"changes", &"colors"]],
	"transition-opacity": [[&"changes", &"opacity"]],
	"transition-shadow": [[&"changes", &"colors"]],
	"transition-transform": [[&"changes", &"transform"]],
	"transition-none": [[&"changes", &""]],
	"animate-pop": [[&"animation", &"pop"]],
	"animate-pulse": [[&"animation", &"pulse"]],
	"animate-none": [[&"animation", &""]],
	"select-none": [], "group": [], "outline-none": [], "outline-hidden": [], "touch-none": [], "isolate": [],
}

static func _rules_of(word: String) -> Array[Array]:
	if word in SIMPLE:
		var simple: Array[Array] = []
		for rule: Array in SIMPLE[word]: simple.append([rule[0], PLAIN, rule[1]])
		return simple
	# Room to the edges of the screen, and to whatever a phone has there
	if word == "screen-edges": return _screen_edges("3")
	if word == "wide-screen-edges": return _screen_edges("4")
	var is_negative := word.begins_with("-")
	var name := word.trim_prefix("-")
	var bracket := name.find("[")
	var dash := name.rfind("-", bracket) if bracket >= 0 else name.rfind("-")
	if name.begins_with("max-w-") or name.begins_with("max-h-") or name.begins_with("min-w-") or name.begins_with("min-h-"): dash = 5
	var kind := name.left(dash)
	var value := name.substr(dash + 1)
	match kind:
		"p", "px", "py", "pl", "pr", "pt", "pb": return _each(_sides("pad_", kind.substr(1)), EDGE, _length(value))
		"m", "mx", "my", "ml", "mr", "mt", "mb":
			var room := INF if value == "auto" else _pixels(value) * (-1 if is_negative else 1)
			return _each(_sides("margin_", kind.substr(1)), PLAIN, room)
		"gap": return _each([&"gap_x", &"gap_y"], PLAIN, _pixels(value))
		"gap-x": return [[&"gap_x", PLAIN, _pixels(value)]]
		"gap-y": return [[&"gap_y", PLAIN, _pixels(value)]]
		"w", "h", "size":
			var names := { "w": [&"width"], "h": [&"height"], "size": [&"width", &"height"] }[kind] as Array
			if value in ["auto", "fit", "max"]:
				var rules := _each(names, PLAIN, UiLength.NONE)
				if kind == "h" and value == "fit": rules.append([&"fits_height", PLAIN, true])
				if kind != "h": rules.append([&"width_kind", PLAIN, { "auto": UiStyle.NATURAL, "fit": UiStyle.FIT, "max": UiStyle.MAX }[value]])
				return rules
			return _each(names, LENGTH, _length(value))
		"max-w", "max-h", "min-w", "min-h":
			var name_of := StringName(kind.left(3) + ("_width" if kind.ends_with("w") else "_height"))
			return [[name_of, PLAIN, UiLength.NONE]] if value == "none" else [[name_of, LENGTH, _length(value)]]
		"basis": return [[&"basis", LENGTH, _length(value)]]
		"inset", "inset-x", "inset-y", "left", "right", "top", "bottom":
			var sides: Array = { "inset": [&"left", &"top", &"right", &"bottom"], "inset-x": [&"left", &"right"], "inset-y": [&"top", &"bottom"] }.get(kind, [StringName(kind)])
			if value == "auto": return _each(sides, PLAIN, UiLength.NONE)
			return _each(sides, LENGTH, ("0px-" if is_negative else "") + _length(value))
		"translate", "translate-x", "translate-y":
			var ways: Array = { "translate-x": [&"move_x"], "translate-y": [&"move_y"] }.get(kind, [&"move_x", &"move_y"])
			return _each(ways, LENGTH, ("0px-" if is_negative else "") + _length(value))
		"items", "justify", "content", "self", "justify-self":
			var field: StringName = { "items": &"align", "justify": &"justify", "content": &"content", "self": &"self_align", "justify-self": &"self_justify" }[kind]
			return [[field, PLAIN, UiStyle.ALIGNS[value]]]
		"grid-cols": return [[&"columns", PLAIN, value.trim_prefix("[").trim_suffix("]")]]
		"grid-rows": return [[&"rows", PLAIN, value.trim_prefix("[").trim_suffix("]")]]
		"col-span": return [[&"span", PLAIN, 99 if value == "full" else int(value)]]
		"aspect": return [[&"aspect", PLAIN, float(value.get_slice("/", 0)) / float(value.get_slice("/", 1))]]
		"z": return [[&"is_above", PLAIN, int(value)]]
		"bg": return [[&"back", COLOR, _paint(value)]]
		"font":
			if value in UiStyle.WEIGHTS: return [[&"weight", PLAIN, UiStyle.WEIGHTS[value]]]
			return [[&"family", PLAIN, StringName(value)]]
		"leading":
			if value in UiStyle.LEADINGS: return [[&"leading", PLAIN, UiStyle.LEADINGS[value]]]
			return [[&"leading", PLAIN, -_pixels(value)]]
		"line-clamp": return [[&"cuts", PLAIN, int(value)], [&"is_clipped", PLAIN, true]]
		"opacity": return [[&"opacity", PLAIN, float(value) / 100]]
		"scale": return _each([&"scale_x", &"scale_y"], PLAIN, float(value) / 100)
		"scale-x": return [[&"scale_x", PLAIN, float(value) / 100]]
		"rotate": return [[&"turn", PLAIN, deg_to_rad(float(value)) * (-1 if is_negative else 1)]]
		"origin", "origin-bottom", "origin-top":
			var x := { "left": 0.0, "right": 1.0 }.get(value, 0.5) as float
			var y := { "origin-bottom": 1.0, "origin-top": 0.0 }.get(kind, { "bottom": 1.0, "top": 0.0 }.get(value, 0.5)) as float
			return [[&"origin", PLAIN, Vector2(x, y)]]
		"shadow": return [[&"shadow", PLAIN, UiStyle.SHADOWS.find(value)]]
		"duration": return [[&"time", PLAIN, float(value) / 1000]]
		"icon": return [[&"icon", PLAIN, _pixels(value)]]
		"stroke" when value.is_valid_float(): return [[&"stroke", PLAIN, float(value)]]
		"outline-offset": return [[&"outline_gap", PLAIN, float(value)]]
	if name.begins_with("text-"):
		value = name.substr(5)
		if value in UiStyle.SIZES: return [[&"text_size", PLAIN, UiStyle.SIZES[value].x], [&"text_line", PLAIN, UiStyle.SIZES[value].y]]
		if value.begins_with("["): return [[&"text_size", PLAIN, _pixels(value)]]
		if _is_color(value): return [[&"ink", COLOR, _paint(value)], [&"has_ink", PLAIN, true]]
	if name.begins_with("rounded"): return _rounded(name.trim_prefix("rounded").trim_prefix("-"))
	if name.begins_with("border"): return _border(name.trim_prefix("border").trim_prefix("-"))
	if name.begins_with("ring"):
		value = name.substr(5)
		if _is_color(value): return [[&"ring_color", COLOR, _paint(value)]]
		return [[&"ring", PLAIN, float(value.trim_prefix("[").trim_suffix("px]"))]]
	if name.begins_with("outline-"):
		value = name.substr(8)
		if _is_color(value): return [[&"outline_color", COLOR, _paint(value)]]
		return [[&"outline", PLAIN, float(value)]]
	push_error("No class called " + word)
	return []

static func _sides(start: String, which: String) -> Array:
	var sides: Array = {
		"": ["left", "top", "right", "bottom"], "x": ["left", "right"], "y": ["top", "bottom"], "l": ["left"], "r": ["right"], "t": ["top"], "b": ["bottom"],
	}[which]
	return sides.map(func(side: String) -> StringName: return StringName(start + side))

static func _screen_edges(room: String) -> Array[Array]:
	var rules: Array[Array] = []
	for side: String in ["left", "top", "right", "bottom"]:
		rules.append([StringName("pad_" + side), EDGE, "max(--spacing(%s),env(safe-area-inset-%s))" % [room, side]])
	return rules

static func _rounded(text: String) -> Array[Array]:
	var parts := text.split("-")
	var corners: Dictionary[String, Array] = {
		"t": [&"radius_tl", &"radius_tr"], "b": [&"radius_bl", &"radius_br"], "l": [&"radius_tl", &"radius_bl"], "r": [&"radius_tr", &"radius_br"],
		"tl": [&"radius_tl"], "tr": [&"radius_tr"], "br": [&"radius_br"], "bl": [&"radius_bl"],
	}
	var which: Array = corners.get(parts[0], [&"radius_tl", &"radius_tr", &"radius_br", &"radius_bl"])
	return _each(which, PLAIN, UiStyle.RADII[parts[-1]])

static func _border(text: String) -> Array[Array]:
	if _is_color(text): return [[&"line_color", COLOR, _paint(text)]]
	var parts := text.split("-", false)
	var side := parts[0] if parts.size() and parts[0] in ["x", "y", "l", "r", "t", "b"] else ""
	var width := float(parts[-1]) if parts.size() and parts[-1].is_valid_float() else 1.0
	return _each(_sides("line_", side), PLAIN, width)
