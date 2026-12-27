class_name Surface
extends RefCounted
## What someone stands on.

var height: float
## Null on the ground, a dock or a bridge.
var prop: Prop


func _init(its_height: float, its_prop: Prop) -> void:
	height = its_height
	prop = its_prop
