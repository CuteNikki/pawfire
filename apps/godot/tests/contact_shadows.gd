extends "res://tests/checks.gd"
# The darkness under everyone who moves: there without moving shadows, at once when the setting changes, and never added to that of those
# who sit or lie

const JUMPS := 0.7
const FAR_UP := 3.0
const IN_WATER := -1.0

var _heaven := Heaven.new()
var _shadow := ContactShadow.new()

func run() -> void:
	root.add_child(_heaven)
	root.add_child(_shadow)
	for kind: String in ["fine", "off", "simple", "static", "fine"]:
		var is_under := kind in ["off", "static"]
		_heaven.set_shadows(kind)
		is_equal(_strength(0.0, 0.0) > 0.0, is_under, "under someone who stands, with " + kind)
		is_equal(_strength(0.0, JUMPS) > 0.0, is_under, "under someone who jumps, with " + kind)
		is_equal(_strength(0.0, FAR_UP), 0.0, "far below someone, with " + kind)
		is_equal(_strength(0.0, IN_WATER), 0.0, "in the water, with " + kind)
		is_equal(_strength(1.0, 0.0), 1.0, "under someone who lies, with " + kind)
	_heaven.set_shadows("off")
	is_true(_strength(0.0, JUMPS) < _strength(0.0, 0.0), "fainter the higher someone jumps")
	_heaven.set_shadows("simple")
	_shadow.free()
	_heaven.free()

func _strength(rest: float, above: float) -> float:
	_shadow.show_for(rest, 0.0, Vector3.UP, above)
	return _shadow._strength if _shadow.visible else 0.0
