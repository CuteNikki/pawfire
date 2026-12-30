class_name UiSnug
extends Container
# A text and what's right behind it. The text is as wide as it is, and cut off where there's no more room.

const GAP := 6.0

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE

# What the text says. One that may be cut off is as wide as before for Godot when it changes, so nobody would make room for it.
var says := "":
	set(next):
		says = next
		queue_sort()

static func of(text: Dictionary, behind: Variant) -> Dictionary: return H.of(UiSnug, { &"says": text.set.text }, [text, behind])

func _get_minimum_size() -> Vector2:
	var needed := Vector2.ZERO
	for child: Control in get_children():
		var least := child.get_combined_minimum_size()
		needed = Vector2(needed.x + least.x + (GAP if needed.x else 0.0), maxf(needed.y, least.y))
	return needed

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN: return
	var behind := 0.0
	for child: Control in get_children().slice(1): behind += child.get_combined_minimum_size().x + GAP
	var at := 0.0
	for child: Control in get_children():
		var wide := child.get_combined_minimum_size().x
		if child is Label: wide = minf(ceilf(child.get_theme_font(&"font").get_string_size(child.text, HORIZONTAL_ALIGNMENT_LEFT, -1, child.get_theme_font_size(&"font_size")).x) + 1, size.x - behind)
		fit_child_in_rect(child, Rect2(at, 0, wide, size.y))
		at += wide + GAP
