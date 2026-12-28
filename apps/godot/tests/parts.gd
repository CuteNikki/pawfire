extends "res://tests/checks.gd"
# What characters are made of: how many triangles each piece has at most, close by, further away and far away, and whether arms
# have gaps where they bend. A new piece that needs more than this costs more than it shows.

const MOST := {
	head = [6600, 2300, 700],
	body = [6500, 2000, 750],
	clothes = [7000, 2600, 1000],
	hat = [5700, 1800, 800],
	neck = [2600, 800, 300],
	glasses = [1200, 850, 300],
	face = [2000, 700, 250],
	back = [2100, 700, 250],
}
# With everything on
const WHOLE := [26500, 8900, 3400]
const LEVELS := 3
const LOOKS := 300
# The number of arms among the pieces, and where in the four numbers of a corner that is, and which joints of the shapes are the left one's
const ARM := 1
const LEFT: Array[int] = [2, 14, 15, 16, 20]
const PIECE_AT := 6
const PIECES := 8

func run() -> void:
	for file in ResourceLoader.list_directory(CharacterShapes.FOLDER):
		var part := load(CharacterShapes.FOLDER + file) as CharacterPart
		if not part: continue
		var name := file.trim_suffix(".res")
		var level := int(name.right(1))
		var kind := _kind_of(name)
		var count := part.index().size() / 3
		is_true(count <= MOST[kind][level], "%s has %d triangles, and should have %d at most" % [name, count, MOST[kind][level]])
		# Sleeves are open where nobody sees it
		if kind == "body": is_equal(_gaps(part), 0, "%s: edges of arms with only one side" % name)
	# Hats, glasses and masks are of several pieces
	for species: String in Looks.SPECIES:
		for level in LEVELS:
			for hat: String in Looks.HATS: is_few("hat", { hat = hat, species = species }, level)
			for glasses: String in Looks.GLASSES: is_few("glasses", { glasses = glasses, species = species }, level)
			for face: String in Looks.FACES: is_few("face", { face = face, species = species }, level)
	var random := PawRandom.new(5)
	for i in LOOKS:
		var look := Looks.random_look(random.next)
		for level in LEVELS:
			var sum := 0
			for piece in CharacterShapes.key_of(look, level).split(" "):
				var part := CharacterShapes._part(piece.get_slice("/", 0))
				sum += part.index(piece.get_slice("/", 1) if "/" in piece else "").size() / 3
			is_true(sum <= WHOLE[level], "%d triangles for %s" % [sum, CharacterShapes.key_of(look, level)])

func is_few(kind: String, what: Dictionary, level: int) -> void:
	var sum := 0
	for piece in CharacterShapes.key_of({ clothes = "none", hat = "none", glasses = "none", neck = "none", back = "none" }.merged(what, true), level).split(" "):
		if piece.begins_with(kind + "-"): sum += CharacterShapes._part(piece).index().size() / 3
	is_true(sum <= MOST[kind][level], "%s has %d triangles at level %d, and should have %d at most" % [what, sum, level, MOST[kind][level]])

static func _kind_of(name: String) -> String:
	var first := name.get_slice("-", 0)
	if first in MOST: return first
	return "body" if "-body-" in name else "head"

# Every edge of a closed shape is there as often one way as the other. Corners in the same place are the same one.
static func _gaps(part: CharacterPart) -> int:
	var edges: Dictionary[Array, int] = {}
	var index := part.index()
	for i in range(0, index.size(), 3):
		if int(part.own.decode_half(index[i] * CharacterShapes.OWN_BYTES + PIECE_AT)) / PIECES != ARM: continue
		var is_left := part.joints[index[i] * 4] in LEFT
		for k in 3:
			var from := part.positions[index[i + k]]
			var to := part.positions[index[i + (k + 1) % 3]]
			if from == to: continue
			var key := [is_left, from, to] if from < to else [is_left, to, from]
			edges[key] = edges.get(key, 0) + (1 if from < to else -1)
	return edges.values().filter(func(sides: int) -> bool: return sides != 0).size()
