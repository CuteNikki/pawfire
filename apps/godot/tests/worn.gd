class_name Worn
extends RefCounted
# What someone wears on their face, as the corners of it, and how far that gets into somebody else

const CELL := 0.012

static var _known: Dictionary[String, PackedVector3Array] = {}

# Seen from the middle of the head
static func corners(look: Dictionary) -> PackedVector3Array:
	var key := "%s %s %s" % [look.species, look.glasses, look.face]
	if key in _known: return _known[key]
	var bare := look.merged({ glasses = "none", face = "none", hat = "none", clothes = "none", neck = "none", back = "none" }, true)
	var had := {}
	for spot in _all(bare): had[spot.snappedf(0.0001)] = true
	var out := PackedVector3Array()
	for spot in _all(bare.merged({ glasses = look.glasses, face = look.face }, true)): if spot.snappedf(0.0001) not in had: out.append(spot)
	_known[key] = out
	return out

static func _all(look: Dictionary) -> PackedVector3Array:
	return CharacterShapes.take(CharacterShapes.key_of(look, 0), true).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

# How far what `one` wears there is in the head of the other, in metres, and below 0 how far it's away from that
static func in_head(one: Animal, other: Animal) -> float:
	var over := other.head_place().orthonormalized().affine_inverse() * one.head_place().orthonormalized()
	var most := -INF
	for spot in corners(one.look):
		var at := over * spot
		most = maxf(most, CharacterShapes.on_head(at.normalized(), other.trunk.hat).length() - at.length())
	return most

# How much of what both wear there is in the same place
static func tangled(one: Animal, other: Animal) -> int:
	var over := other.head_place().orthonormalized().affine_inverse() * one.head_place().orthonormalized()
	var cells := {}
	for spot in corners(other.look): cells[Vector3i((spot / CELL).round())] = true
	var both := 0
	for spot in corners(one.look): both += int(Vector3i((over * spot / CELL).round()) in cells)
	return both
