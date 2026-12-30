class_name SettledField
extends UiField
# A field whose text only counts once nobody has typed for a while, went on to something else or closed it

# With what counts of the text, or "" if it can't be what it's about, such as none at all
signal settled(text: String)

var after := 0.7
# The last one that could. It's back once they go on to something else, as the field would say otherwise than what counts.
var _last := ""
var _is_waiting := false
var _timer := Timer.new()

func _init() -> void:
	super()
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_settle)
	typed.connect(func(_text: String) -> void:
		_is_waiting = true
		_timer.start(after))
	focus_entered.connect(func() -> void: _last = text)
	focus_exited.connect(func() -> void:
		_settle()
		shown = _last)
	tree_exiting.connect(_settle)

# Someone else may have changed it while they type. What they make of it counts after that, but what's shown now if that's nothing.
func _is_typing(next: String) -> bool:
	if has_focus() and text != next: _last = next
	return super(next) or has_focus() and _is_waiting and text != next

func _settle() -> void:
	if not _is_waiting: return
	_is_waiting = false
	_timer.stop()
	var clean: String = cleans.call(text)
	if clean: _last = clean
	settled.emit(clean)
