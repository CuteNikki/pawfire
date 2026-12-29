class_name UiCircle
extends CenterContainer
# A circle around an icon

func _draw() -> void: draw_circle(size / 2, minf(size.x, size.y) / 2, UiButton.behind(self, queue_redraw), true, -1, true)
