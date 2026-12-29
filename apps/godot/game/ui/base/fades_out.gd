class_name FadesOut
extends MarginContainer
# What's in it can be seen through more and more until it's gone. Whoever has put it there takes it out then.

# How long that takes, in ms
const FADES := 500.0

# When it's gone, in what Time.get_ticks_msec() counts
var at := 0

func _init() -> void: mouse_filter = MOUSE_FILTER_IGNORE

func _process(_seconds: float) -> void:
	var left := at - Time.get_ticks_msec()
	var next := 1.0 if left >= FADES or Ui.is_calm else maxf(0, left / FADES)
	if modulate.a != next: modulate.a = next
