class_name FlatLand
extends Land
# A plain meadow as high as `ground`, with a fire where `fire` is, and the sea past `coast` on +x, for scenes that need no island

const DEEP := 1.5
var ground := 0.0
var coast := INF

func _init(its_ground: float, fire: Vector2, its_coast := INF) -> void:
	super(&"small", 1, false)
	ground = its_ground
	coast = its_coast
	fires = [Point.new(fire.x, fire.y)]
	spawn = Point.new()

func terrain_height(x: float, _z: float) -> float: return ground if x < coast else -DEEP
func floor_height(x: float, z: float, _y := INF) -> float: return terrain_height(x, z)
func is_by_planks(_x: float, _z: float) -> bool: return false
func deck_at(_x: float, _z: float) -> Deck: return null
func is_deep(x: float, _z: float, _y := INF) -> bool: return x >= coast
func in_spring(_x: float, _y: float, _z: float) -> float: return 0.0
func fire_near(_x: float, _z: float) -> Point: return fires[0]
func near(_x: float, _z: float) -> Array[Prop]: return []
