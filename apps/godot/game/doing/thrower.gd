class_name Thrower
extends Node3D
# Someone making, holding and throwing a snowball: Thrower in snow.ts of Pawfire. It doesn't draw anything yet.

var phase := &""
var time := 0.0
var is_ready: bool:
	get: return phase == &"hold"

var _animal: Animal


func _init(animal: Animal) -> void: _animal = animal


func scoop() -> void: _start(&"scoop")
func have() -> void: _start(&"hold")
func throw(_yaw: float) -> void: _start(&"throw")
func stop() -> void: phase = &""


func _start(next: StringName) -> void:
	phase = next
	time = 0.0


func update(seconds: float, _has_no_paws := false) -> void:
	time += seconds
	if phase == &"scoop" and time > SnowballRules.SCOOP: _start(&"hold")
	if phase == &"throw" and time > SnowballRules.WIND_UP + 0.3: stop()
