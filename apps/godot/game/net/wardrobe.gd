class_name Wardrobe
extends RefCounted
# How the player changes their character, from store.ts. It's sent and saved by itself a moment later.

# What's said about the first one of its kind
const FIRST := "Your first!"

var session: Session
# The fur the player had as each animal, and the colors of each hat and piece of clothing, to find them like that again
var coats := Looks.SPECIES_COATS.duplicate()
var hat_colors := Looks.HAT_COLORS.duplicate()
var glasses_colors := Looks.GLASSES_COLORS.duplicate()
var face_colors := Looks.FACE_COLORS.duplicate()
var clothes_colors := Looks.CLOTHES_COLORS.duplicate()
var back_colors := Looks.BACK_COLORS.duplicate()

func _init(its_session: Session) -> void: session = its_session

# Any parts of a look
func change(parts: Dictionary) -> void: session.update({ look = session.look.merged(parts, true) })

# The same for something to wear, which takes off what it has no room for
func _put_on(part: String, parts: Dictionary) -> void: session.update({ look = Looks.fitting(session.look.merged(parts, true), part) })

# Those parts of what the player looks like now
func parts_of(wanted: Array[String]) -> Dictionary:
	var parts := {}
	for part in wanted: parts[part] = session.look[part]
	return parts

func set_species(species: String) -> void:
	coats[session.look.species] = parts_of(["coat", "pattern", "mark", "nose", "beans"])
	change({ species = species }.merged(coats[species]))

func set_hat(hat: String) -> void:
	if session.look.hat != "none": hat_colors[session.look.hat] = parts_of(["hatColor", "hatPattern", "hatMark"])
	_put_on("hat", { hat = hat }.merged(hat_colors[hat]))

func set_glasses(glasses: String) -> void:
	if session.look.glasses != "none": glasses_colors[session.look.glasses] = parts_of(["glassesColor"])
	_put_on("glasses", { glasses = glasses }.merged(glasses_colors[glasses]))

func set_face(face: String) -> void:
	if session.look.face != "none": face_colors[session.look.face] = parts_of(["faceColor"])
	_put_on("face", { face = face }.merged(face_colors[face]))

func set_clothes(clothes: String) -> void:
	if session.look.clothes != "none": clothes_colors[session.look.clothes] = parts_of(["clothesColor", "clothesPattern", "clothesMark"])
	change({ clothes = clothes }.merged(clothes_colors[clothes]))

func set_back(back: String) -> void:
	if session.look.back != "none": back_colors[session.look.back] = parts_of(["backColor", "backPattern", "backMark"])
	change({ back = back }.merged(back_colors[back]))

# Both eyes, as long as they are the same
func set_eyes(color: String) -> void:
	change({ eyes = color, otherEye = color } if session.look.eyes == session.look.otherEye else { eyes = color })

# Saves the character as it is now, next to the others
func keep() -> void:
	if session.kept.size() < Saves.KEPT_LOOKS and not Saves.has_look(session.kept, session.look): session.update({ kept = session.kept + [session.look] })

func drop(look: Dictionary) -> void:
	session.update({ kept = session.kept.filter(func(other: Dictionary) -> bool: return not Looks.is_same_look(other, look)) })

# Puts something into the player's collection. Says what's special about it, or "".
func count_catch(caught: Dictionary) -> String:
	var before: Dictionary = session.catches.get(Collection.find_of(caught), {})
	session.update({ catches = Collection.add_catch(session.catches, caught, session.storage.read_counter(), CampTime.calendar()) })
	if not before: return FIRST
	if caught.size > before.biggest: return "Your biggest!"
	return "Your smallest!" if caught.size < before.smallest else ""
