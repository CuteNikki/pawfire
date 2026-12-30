class_name SettledField
extends UiField
# A field whose text only counts once nobody has typed for a while, went on to something else or closed it

signal settled(text: String)

var after := 0.7
# Whether a text can be what it's about. One that can't, such as none at all, makes way for the last one that could, once they go on
# to something else: the field would say otherwise than what counts.
var takes := func(typed: String) -> bool: return typed != ""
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
		if not takes.call(text): shown = _last)
	tree_exiting.connect(_settle)

func _settle() -> void:
	if not _is_waiting: return
	_is_waiting = false
	_timer.stop()
	if takes.call(text): _last = text
	settled.emit(text)
