class_name MicrophoneSign
extends Control
# Whether someone in the party has their microphone on, which fills up the louder they are

const SIDE := 28.0
const ICON := 16.0

var id := ""
var _loud := -1.0

func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(_seconds: float) -> void:
	var now := snappedf(Ui.game.loudness_in_party(id), 0.1)
	if now == _loud: return
	_loud = now
	queue_redraw()

func _draw() -> void:
	if _loud < 0: return
	draw_circle(size / 2, SIDE / 2, Ui.color(&"primary", 0.35 + 0.65 * _loud), true, -1, true)
	draw_texture_rect(UiIcon.of(&"mic"), Rect2((size - Vector2(ICON, ICON)) / 2, Vector2(ICON, ICON)), false, Ui.color(&"primary-foreground"))
