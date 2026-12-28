class_name Morsel
extends MeshInstance3D
# Something to eat with a stick through it, along z from 0 to its length: Morsel in foods.ts of Pawfire. `food` is one of
# `Cooking.FOODS` or something they caught.

# The longest there can be on a stick, in metres. Bigger fish shrink a little.
const LONGEST := 0.4
# How much is left of the length of something, before and after each bite
const LEFT: Array[float] = [1.0, 0.68, 0.36, 0.0]
# How much of what the fire does to the outside can be seen inside
const COOKED_THROUGH := 0.25
# What the fire does to its color, which is multiplied with these: how long it was over it, where 1 is just right, and linear
static var BROWNED: Array = [
	[0.0, "#ffffff"], [Cooking.STAGE_STARTS.warm, "#fff3e0"], [Cooking.STAGE_STARTS.golden, "#f6c684"], [1.1, "#e4aa6a"],
	[Cooking.STAGE_STARTS.dark, "#96623f"], [Cooking.STAGE_STARTS.burning, "#4a322b"], [Cooking.STAGE_STARTS.burning + 0.4, "#2c2526"],
].map(func(one: Array) -> Array: return [one[0], Paints.linear(Color(one[1]))])

# As long as some of them are, until the browser has its shape
var length := 0.2
var _food: Variant
# Not there yet while this is null
var _shapes: HeldShapes
var _name: String
var _is_fish: bool
var _paint: ShaderMaterial
var _bites := 0
var _done := 0.0
# How its shape lies on the stick
var _own := Transform3D.IDENTITY


static func left_after(bites: int) -> float: return LEFT[mini(bites, LEFT.size() - 1)]


func _init(food: Variant) -> void:
	_food = food
	_is_fish = food is Dictionary
	_name = food.kind if _is_fish else food
	if _is_fish: length = minf(Prize.length_of(food), LONGEST)
	Later.when_there(Later.THINGS, _take_shape)


func _take_shape() -> void:
	_shapes = HeldShapes.open("fish" if _is_fish else "foods")
	if _is_fish: _paint = Prize.paint_for(_food, _shapes, _name)
	else:
		length = _shapes.lengths[_name]
		_paint = HeldShapes.paint(_shapes.colors_of(_name), HeldShapes.USUAL_LINE * HeldShapes.SMALL)
	material_override = _paint
	_show_bites()
	_show_brown()


# Has been bitten into so many `times`
func bitten(times: int) -> void:
	if times == _bites: return
	_bites = times
	if _shapes: _show_bites()


func _show_bites() -> void:
	var times := _bites
	visible = left_after(times) > 0.0
	if not visible: return
	mesh = _shapes.meshes[_name if times == 0 else "%s-%d" % [_name, times]]
	# Whole ones look along x, and are on the stick with their tail first
	_own = Transform3D.IDENTITY
	if _is_fish and times == 0: _own = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.0, 0.0, length / 2.0))
	if _is_fish: _own.basis *= length


# `done` is how long it was over the fire, where 1 is just right
func brown(done: float) -> void:
	if done == _done: return
	_done = done
	if _shapes: _show_brown()


func _show_brown() -> void:
	var done := _done
	var color: Vector3 = BROWNED[-1][1]
	for i in range(1, BROWNED.size()):
		if done >= BROWNED[i][0]: continue
		color = BROWNED[i - 1][1].lerp(BROWNED[i][1], inverse_lerp(BROWNED[i - 1][0], BROWNED[i][0], done))
		break
	_paint.set_shader_parameter(&"browned", color)
	_paint.set_shader_parameter(&"browned_inside", Vector3.ONE.lerp(color, COOKED_THROUGH))


# How far along the stick it begins, in metres
func put_at(along: float) -> void: transform = Transform3D(_own.basis, _own.origin + Vector3(0.0, 0.0, along))
