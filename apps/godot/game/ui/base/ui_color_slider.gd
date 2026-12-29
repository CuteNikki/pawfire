class_name UiColorSlider
extends UiSlider
# A slider with the colors that it goes through along its track

const HIGH := 12.0

# From its left end to the right one
var stops := PackedColorArray():
	set(next):
		stops = next
		_track.queue_redraw()
var _track := Control.new()

func _init() -> void:
	super()
	# Its own track is left out, and this one is behind its knob
	for part: StringName in [&"slider", &"grabber_area", &"grabber_area_highlight"]: add_theme_stylebox_override(part, StyleBoxEmpty.new())
	_track.show_behind_parent = true
	_track.mouse_filter = MOUSE_FILTER_IGNORE
	_track.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_track.draw.connect(_draw_track)
	add_child(_track, false, INTERNAL_MODE_FRONT)

func _draw_track() -> void:
	if stops.size() < 2: return
	var reach := HIGH / 2
	var from := UiTheme.THUMB_GLOW + reach
	var to := size.x - from
	# Before it has its place
	if to <= from: return
	var middle := size.y / 2
	_track.draw_circle(Vector2(from, middle), reach, stops[0], true, -1, true)
	_track.draw_circle(Vector2(to, middle), reach, stops[-1], true, -1, true)
	# One piece for each step, or the colors would run across the track
	var step := (to - from) / (stops.size() - 1)
	for i in stops.size() - 1:
		var left := from + step * i
		var corners := PackedVector2Array([Vector2(left, middle - reach), Vector2(left + step, middle - reach), Vector2(left + step, middle + reach), Vector2(left, middle + reach)])
		_track.draw_polygon(corners, PackedColorArray([stops[i], stops[i + 1], stops[i + 1], stops[i]]))
