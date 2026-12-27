class_name Spring
extends Point
## A hot spring, and how high its water is. How wide it is and what's around it is in `Spot.SPRING`.

var water: float


func _init(at_x := 0.0, at_z := 0.0, its_water := 0.0) -> void:
	super(at_x, at_z)
	water = its_water
