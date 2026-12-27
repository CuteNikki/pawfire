class_name Skewer
extends Node3D
# Someone's stick, and what's on it: Skewer in skewer.ts of Pawfire. It doesn't draw anything yet.

const DONE := 4.56

var phase := &""
var time := 0.0
var stage := &"raw"
var food: Node3D
var at := Vector3.ZERO
var bond: Skewer
var bond_gave := false
var bites := 0
var chews := 0
var is_crisp := false
var charred := false
var sticks := 0
var stick_is_wet := false
var offers: Dictionary:
	get: return _snack if phase == &"hold" else {}

var _snack := {}
var _animal: Animal


func _init(animal: Animal) -> void: _animal = animal


func take(snack: Dictionary, _already := false) -> void:
	_snack = snack
	_start(&"roast" if snack.taken == null else &"hold")


func give(other: Skewer) -> void:
	if not phase: return
	bond = other
	bond_gave = true
	_start(&"give")


func get_from(snack: Dictionary, other: Skewer) -> void:
	take(snack)
	bond = other
	bond_gave = false


func eat() -> void: if phase: _start(&"eat")
func stop() -> void: phase = &""
func stir(_splashes: Splashes) -> void: pass


func _start(next: StringName) -> void:
	phase = next
	time = 0.0


func update(seconds: float, now: float, _has_no_paws := false, _others: Array[Animal] = []) -> void:
	time += seconds
	if _snack and phase == &"roast": stage = StringName(Cooking.stage_of(_snack, now))
	if (phase == &"eat" and time > DONE) or (phase == &"give" and time > 1.0): stop()
