class_name Snowballs
extends Node3D
# All snowballs in the air: snowballs.ts of Pawfire. It doesn't do anything yet.

signal thrown(at: Vector3)
signal hit(to: String)
signal landed(at: Vector3, on: StringName, way: Vector3)


static func paw_of(at: Vector3, yaw: float, speed := Vector2.ZERO) -> Vector3:
	var ahead := Vector3(sin(yaw), 0.0, cos(yaw)) * SnowballRules.AHEAD
	var aside := Vector3(-cos(yaw), 0.0, sin(yaw)) * SnowballRules.ASIDE
	return at + ahead + aside + Vector3(speed.x, 0.0, speed.y) * SnowballRules.WIND_UP + Vector3.UP * SnowballRules.HIGH


static func aim(_from: Vector3, yaw: float, _pitch: float, _targets: Array) -> Dictionary:
	return { velocity = Vector3(sin(yaw), 0.2, cos(yaw)).normalized() * SnowballRules.SPEED, target = null }


func add(_id: String, _from: Vector3, _velocity: Vector3, _others: Array[Prop] = []) -> void: pass
func end(_id: String) -> Vector3: return Vector3.ZERO
func clear() -> void: pass
func preview(_aimed: Dictionary, _others: Array[Prop] = []) -> void: pass
func update(_seconds: float, _mine: String, _targets: Dictionary) -> void: pass
