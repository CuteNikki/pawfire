class_name SettledField
extends UiField
# A field whose text only counts once nobody has typed for a while, went on to something else or closed it

signal settled(text: String)

var after := 0.7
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
	focus_exited.connect(_settle)
	tree_exiting.connect(_settle)

func _settle() -> void:
	if not _is_waiting: return
	_is_waiting = false
	_timer.stop()
	settled.emit(text)
