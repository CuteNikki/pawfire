class_name Footfalls
extends RefCounted
# Counts someone's steps, by how high up they are: every time they come down is one (footfalls.ts)

# How many there have been
var count := 0
var _height := 0.0
var _falling := false

func update(height: float) -> void:
	if _falling and (height == 0.0 or height > _height):
		count += 1
		_falling = false
	elif height != _height: _falling = height < _height
	_height = height
