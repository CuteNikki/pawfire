class_name Choreography
extends RefCounted
## Which moves a dance is made of, and when: the same for everyone who dances it, on every screen.

var seed_: int
## When it began, on the server's clock in ms.
var since: float
var style := 0
var side := 1
var _takes := Takes.new()


func _init(dance_seed: int, dance_since: float) -> void:
	seed_ = dance_seed
	since = dance_since


## The move that many seconds into the dance.
func at(seconds: float) -> void:
	_takes.update(&"dance", seed_, seconds, 0)
	# A dance whose number is that of a move has no others
	style = seed_ if seed_ < Poses.POSES[&"dance"].size() else _takes.style
	side = _takes.side
