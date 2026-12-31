class_name Wardrobe
extends RefCounted
# How the player changes their character, from store.ts. It's sent and saved by itself a moment later.

# What's said about the first one of its kind
const FIRST := "Your first!"
# What there is in several kinds, and which parts of a look belong to each of those
const PARTS := {
	species = ["coat", "pattern", "mark", "nose", "beans"],
	hat = ["hatColor", "hatPattern", "hatMark"],
	glasses = ["glassesColor"],
	face = ["faceColor"],
	clothes = ["clothesColor", "clothesPattern", "clothesMark"],
	back = ["backColor", "backPattern", "backMark"],
}
const USUAL := { species = Looks.SPECIES_COATS, hat = Looks.HAT_COLORS, glasses = Looks.GLASSES_COLORS, face = Looks.FACE_COLORS, clothes = Looks.CLOTHES_COLORS, back = Looks.BACK_COLORS }

var session: Session
# The fur the player had as each animal, and the colors of each hat and whatever else there is to wear, to find them like that again.
# It stays on this device, and only has what the player changed.
var changed := {}

func _init(its_session: Session) -> void:
	session = its_session
	changed = _parse(session.storage.read_part(Storage.COLORS))

static func _parse(saved: Dictionary) -> Dictionary:
	var known := {}
	for part: String in PARTS:
		known[part] = {}
		if not saved.get(part) is Dictionary: continue
		for kind: Variant in saved[part]:
			var its: Variant = saved[part][kind]
			if not its is Dictionary or not USUAL[part].has(kind): continue
			var look := Looks.known_look(its)
			var colors := {}
			for one: String in PARTS[part]: colors[one] = look[one]
			if colors == its: known[part][kind] = its
	return known

func _remember() -> void:
	var before := changed.duplicate_deep()
	for part: String in PARTS:
		var kind: String = session.look[part]
		if kind == "none": continue
		var its := {}
		for one: String in PARTS[part]: its[one] = session.look[one]
		if its != colors_of(part, kind): changed[part][kind] = its
	if changed != before: session.storage.write(Storage.COLORS, changed)

# Another one, as it looked the last time. What it leaves no room for looks the same again later, too.
func _pick(part: String, kind: String) -> Dictionary:
	_remember()
	return session.look.merged({ part: kind }.merged(colors_of(part, kind)), true)

func colors_of(part: String, kind: String) -> Dictionary: return changed[part].get(kind, USUAL[part][kind])

# Any parts of a look
func change(parts: Dictionary) -> void: session.update({ look = session.look.merged(parts, true) })

func set_species(species: String) -> void: session.update({ look = _pick("species", species) })
# These take off what they have no room for
func set_hat(hat: String) -> void: session.update({ look = Looks.fitting(_pick("hat", hat), "hat") })
func set_glasses(glasses: String) -> void: session.update({ look = Looks.fitting(_pick("glasses", glasses), "glasses") })
func set_face(face: String) -> void: session.update({ look = Looks.fitting(_pick("face", face), "face") })
func set_clothes(clothes: String) -> void: session.update({ look = _pick("clothes", clothes) })
func set_back(back: String) -> void: session.update({ look = _pick("back", back) })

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
