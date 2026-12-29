class_name UiEvery
extends Timer
# Does something once it's there, and again every few seconds for as long as it is, and as someone sees what it's in

var does: Callable
var seconds := 5.0

@onready var _around: CanvasItem = get_parent()

func _ready() -> void:
	timeout.connect(func() -> void: does.call())
	_around.visibility_changed.connect(_follow)
	_follow()

func _follow() -> void:
	if not _around.is_visible_in_tree(): stop()
	elif is_stopped():
		start(seconds)
		does.call()
