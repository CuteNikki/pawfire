class_name FindPictures
extends Studio
# Pictures of what there is to catch, and only their shapes for what the player hasn't caught yet

const PIXELS := Vector2i(336, 192)
const SHEET := Vector2i(4, 10)
# How much of a picture is left free around what's on it
const MARGIN := 1.2
# Turned a little to the camera, so that it isn't flat
const TURN := Vector3(0.12, -0.35, 0)
# One that shows it well
const SIZE := 60.0

var _waiting := {}
var _shown: Prize

func _init() -> void: super(PIXELS, SHEET, true)

func picture_of(find: String, is_known: bool, then: Callable) -> Texture2D:
	var name := "%s %s" % [find, is_known]
	if has(name): return of(name)
	var waiting: Array = _waiting.get_or_add(name, [find, is_known, []])[2]
	if not then in waiting: waiting.append(then)
	return null

func _process(_seconds: float) -> void:
	if not _waiting or not can_take(): return
	if not Later.is_there(Later.THINGS): return
	var name: String = _waiting.keys()[0]
	var wanted: Array = _waiting[name]
	if _shown: _shown.free()
	var shoe := Collection.SHOES.find(wanted[0])
	_shown = Prize.new({ kind = "boot" if shoe >= 0 else wanted[0], size = SIZE, style = maxi(shoe, 0) })
	_shown.rotation = TURN
	_shown.scale = Vector3.ONE * _shown.length
	_shown.paint.set_shader_parameter(&"studio", IN_STUDIO if wanted[1] else AS_SHAPE)
	stage.add_child(_shown)
	var box := _shown.transform * _shown.mesh.get_aabb()
	high = maxf(box.size.y, box.size.x * cell.y / cell.x) * MARGIN
	var center := box.get_center()
	middle = Vector2(center.x, center.y)
	take(name)
	for then: Callable in wanted[2]: if then.is_valid(): then.call()
	_waiting.erase(name)
