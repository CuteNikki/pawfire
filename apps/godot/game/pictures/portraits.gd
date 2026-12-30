class_name Portraits
extends Studio
# Pictures of characters' faces for the interface

# What fits in a picture, in metres: a head with its ears, up to the edge of a circle, and how far above the head's its middle is
const FRAME := 1.16
const ABOVE_HEAD := 0.005
# How much more fits in it with a tall hat, as a share of how much higher that is: up to its tip
const TALL_HATS := 1.4
# How much higher than a cat's ears still fit in without that
const FITS := 0.05
const TURN := 0.28
const PIXELS := Vector2i(128, 128)
const SHEET := Vector2i(8, 8)
# When there are many to take: how long it is from one to the next at least, in ms
const APART := 40.0

var _animal: Animal
# Whose look it has on
var _shown := ""
# Looks by their names, and who waits for each
var _waiting := {}
var _taken_at := -APART

func _init() -> void:
	super(PIXELS, SHEET, false)
	high = FRAME
	middle = Vector2(0, Animal.head_height() + ABOVE_HEAD)

static func _name_of(look: Dictionary) -> String:
	var parts := look.keys()
	parts.sort()
	return str(parts.map(func(part: Variant) -> Variant: return look[part]))

# The picture, or null if it's not taken yet: then `then` is called once it is
func picture_of(look: Dictionary, then: Callable) -> Texture2D:
	var name := _name_of(look)
	_show_on(then.get_object_id(), name)
	if has(name): return of(name)
	var waiting: Array = _waiting.get_or_add(name, [look, []])[1]
	if not then in waiting: waiting.append(then)
	return null

func _process(_seconds: float) -> void:
	if not _waiting or ServerClock.here() - _taken_at < APART or not can_take(): return
	# Whoever went through some animals quickly only waits for the faces of the last one
	for one: String in _waiting.keys(): if not _waiting[one][1].any(func(then: Callable) -> bool: return then.is_valid()): _waiting.erase(one)
	if not _waiting: return
	var name: String = _waiting.keys()[0]
	var look: Dictionary = _waiting[name][0]
	if not _animal:
		_animal = Animal.new(look)
		_animal.rotation.y = TURN
		_animal.blinks = false
		stage.add_child(_animal)
	if _shown != name:
		_shown = name
		_animal.set_look(look)
		_animal.figure.set_studio(IN_STUDIO)
	# It looks like the one before until its shape is made
	if not _animal.figure.has_its_shape(): return
	_taken_at = ServerClock.here()
	_frame(look)
	take(name)
	for then: Callable in _waiting[name][1]: if then.is_valid(): then.call()
	_waiting.erase(name)

# Has all of a hat and of long ears be on the picture, and the chin where it always is
func _frame(look: Dictionary) -> void:
	var taller: Dictionary = CharacterShapes.info.hats[look.hat].taller
	var more := maxf(taller.cat * TALL_HATS, taller[look.species] - FITS)
	high = FRAME + more
	middle = Vector2(0, Animal.head_height() + ABOVE_HEAD + more / 2)
