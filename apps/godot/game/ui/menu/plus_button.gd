class_name PlusButton
extends UiButton
# Something round and empty, to save the character as it is now

func _init() -> void:
	holds = false
	theme_type_variation = &"RoundPick"
	size_flags_horizontal = SIZE_EXPAND_FILL

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and custom_minimum_size.y != size.x: set_deferred(&"custom_minimum_size", Vector2(0, size.x))

func _draw() -> void:
	const DASHES := 18
	const ICON := 16.0
	var reach := size.x / 2 - 2
	for i in DASHES: draw_arc(size / 2, reach, TAU * i / DASHES, TAU * (i + 0.55) / DASHES, 6, Ui.color(&"input"), 2, true)
	draw_texture_rect(UiIcon.of(&"plus"), Rect2(size / 2 - Vector2(ICON, ICON) / 2, Vector2(ICON, ICON)), false, Ui.color(&"foreground"))
