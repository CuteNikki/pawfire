class_name UiStyle
extends RefCounted
# How a box looks and how it's laid out, worked out from the names that Pawfire's interface has in its classes (Tailwind's), so
# that both can be compared line by line. Boxes with the same classes in the same state share one. Conditions go before a name, as
# in "sm:p-4" or "hover:bg-accent": see `UiBox.holds` and `Ui.holds`.

enum { ROW, COLUMN, GRID }
enum { START, CENTER, END, STRETCH, BETWEEN, BASELINE, AUTO, NORMAL }
enum { NATURAL, FIT, MAX }

const SIZES: Dictionary[String, Vector2] = {
	"xs": Vector2(12, 1 / 0.75), "sm": Vector2(14, 1.25 / 0.875), "base": Vector2(16, 1.5), "lg": Vector2(18, 1.75 / 1.125),
	"xl": Vector2(20, 1.4), "2xl": Vector2(24, 2 / 1.5), "3xl": Vector2(30, 1.2), "4xl": Vector2(36, 2.5 / 2.25),
}
const WEIGHTS: Dictionary[String, int] = { "normal": 400, "medium": 500, "semibold": 600, "bold": 700, "extrabold": 800 }
const LEADINGS: Dictionary[String, float] = { "none": 1, "tight": 1.25, "snug": 1.375, "normal": 1.5, "relaxed": 1.625 }
const WIDTHS: Dictionary[String, int] = {
	"3xs": 256, "2xs": 288, "xs": 320, "sm": 384, "md": 448, "lg": 512, "xl": 576, "2xl": 672, "3xl": 768, "4xl": 896,
}
const ALIGNS: Dictionary[String, int] = {
	"start": START, "center": CENTER, "end": END, "stretch": STRETCH, "between": BETWEEN, "baseline": BASELINE,
}
const RADII: Dictionary[String, float] = { "none": 0, "sm": 7.2, "md": 10.8, "lg": 14.4, "xl": 21.6, "full": 9999 }
const SHADOWS: Array[String] = ["none", "xs", "sm", "md", "lg", "xl"]

# Where it goes
var is_hidden := false
var display := COLUMN
var is_reversed := false
var wraps := false
var gap_x := 0.0
var gap_y := 0.0
var justify := START
var align := STRETCH
var content := NORMAL
var self_align := AUTO
var self_justify := AUTO
var grow := 0.0
var shrink := 1.0
var basis := UiLength.NONE
var width := UiLength.NONE
var width_kind := NATURAL
var height := UiLength.NONE
var fits_height := false
var min_width := UiLength.NONE
var max_width := UiLength.NONE
var min_height := UiLength.NONE
var max_height := UiLength.NONE
var aspect := 0.0
var pad_left := 0.0
var pad_top := 0.0
var pad_right := 0.0
var pad_bottom := 0.0
# INF is auto
var margin_left := 0.0
var margin_top := 0.0
var margin_right := 0.0
var margin_bottom := 0.0
var position := &"static"
var left := UiLength.NONE
var top := UiLength.NONE
var right := UiLength.NONE
var bottom := UiLength.NONE
var is_clipped := false
var scrolls := false
var scrolls_aside := false
var keeps_gutter := false
var columns := ""
var rows := ""
var span := 1
var divides := false
var is_container := false
# How it looks
var move_x := Vector2.ZERO
var move_y := Vector2.ZERO
var scale_x := 1.0
var scale_y := 1.0
var turn := 0.0
var origin := Vector2(0.5, 0.5)
var back := Color.TRANSPARENT
var line_left := 0.0
var line_top := 0.0
var line_right := 0.0
var line_bottom := 0.0
var line_color := Color.TRANSPARENT
var is_dashed := false
var radius_tl := 0.0
var radius_tr := 0.0
var radius_br := 0.0
var radius_bl := 0.0
var shadow := 0
var ring := 0.0
var ring_color := Color.TRANSPARENT
var outline := 0.0
var outline_gap := 0.0
var outline_color := Color.TRANSPARENT
var opacity := 1.0
var is_invisible := false
var is_above := 0
var changes := &""
var time := Ui.TRANSITION
var animation := &""
var cursor := Control.CURSOR_ARROW
var takes_pointer := AUTO
# Text, which goes for everything within
var text_size := 0.0
var text_line := 0.0
var leading := 0.0
var weight := 0
var family := &""
var has_ink := false
var ink := Color.BLACK
var text_align := -1
var is_one_line := false
var is_wrapped := false
var cuts := 0
var breaks_anywhere := false
var is_tabular := false
var tracking := 0.0
var is_underlined := false
var is_scaled := false
var is_balanced := false
var icon := 0.0
var stroke := 0.0
# Whether anything above says how text is
var is_about_text := false
# Tells whether two of them put things in the same places
var layout_key := 0

# The parts that decide where things go, for `layout_key`
const PLACING: Array[StringName] = [
	&"is_hidden", &"display", &"is_reversed", &"wraps", &"gap_x", &"gap_y", &"justify", &"align", &"content", &"self_align", &"self_justify",
	&"grow", &"shrink", &"basis", &"width", &"width_kind", &"height", &"fits_height", &"min_width", &"max_width", &"min_height", &"max_height",
	&"aspect", &"pad_left", &"pad_top", &"pad_right", &"pad_bottom", &"margin_left", &"margin_top", &"margin_right",
	&"margin_bottom", &"position", &"left", &"top", &"right", &"bottom", &"scrolls", &"scrolls_aside", &"keeps_gutter", &"columns",
	&"rows", &"span", &"divides", &"line_left", &"line_top", &"line_right", &"line_bottom", &"text_size", &"text_line", &"leading",
	&"weight", &"family", &"is_one_line", &"is_wrapped", &"cuts", &"breaks_anywhere", &"is_tabular", &"tracking", &"is_scaled",
	&"is_balanced", &"icon",
]

func seal() -> void:
	is_about_text = (
		text_size != 0.0 or leading != 0.0 or weight != 0 or family != &"" or has_ink or text_align >= 0 or is_one_line or is_wrapped
		or breaks_anywhere or is_tabular or tracking != 0.0 or is_scaled or icon != 0.0 or is_balanced
	)
	var parts: Array = []
	for name in PLACING: parts.append(get(name))
	layout_key = parts.hash()

# The same with some of it changed: for what only the code knows, such as how wide a bar is
func but(changed: Dictionary) -> UiStyle:
	var copy := UiStyle.new()
	for property in _names(): copy.set(property, get(property))
	for property: StringName in changed: copy.set(property, changed[property])
	copy.seal()
	return copy

static var _all_names: Array[StringName] = []

static func _names() -> Array[StringName]:
	if _all_names: return _all_names
	for property in UiStyle.new().get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: _all_names.append(property.name)
	return _all_names
