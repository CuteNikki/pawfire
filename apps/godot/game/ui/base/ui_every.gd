class_name UiEvery
extends Timer
# Does something once it's there, and again every few seconds for as long as it is

var does: Callable
var seconds := 5.0

func _ready() -> void:
	timeout.connect(func() -> void: does.call())
	start(seconds)
	does.call()
