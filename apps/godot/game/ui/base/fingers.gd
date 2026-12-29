class_name Fingers
# Counts fingers from 0 on. Windows and X11 have a new number for every touch, as Safari has, but the first finger is what presses and
# points, and a second one does things besides it. So each has the lowest number that's free for as long as it's there: nobody else has
# to know. Browsers count them in tools/page/shell.html already, which also hears of those that were lifted next to the game.
#
#   window.window_input.connect(Fingers.count)     # before anyone else sees them

static var _numbers: Dictionary[int, int] = {}

static func count(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION or not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	var its: int = event.index
	if event is InputEventScreenTouch and event.pressed and not _numbers.has(its):
		var next := 0
		while next in _numbers.values(): next += 1
		_numbers[its] = next
	event.index = _numbers.get(its, its)
	if event is InputEventScreenTouch and not event.pressed: _numbers.erase(its)
