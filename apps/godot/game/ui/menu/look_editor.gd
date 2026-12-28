class_name LookEditor
extends UiView
# Everything about the player's character to change

const OUTFIT := "Outfit"
# What an outfit is made of, each with options of its own
const PIECES := { hat = "Hat", glasses = "Glasses", face = "Face", neck = "Neck", clothes = "Clothes", back = "Back", floatie = "Floatie", light = "Light" }

var _tab := "Coat"
var _piece := "hat"
var _tries := ""

func mounted() -> void:
	watch(&"look")
	watch_screen()

func _exit_tree() -> void: _try("")

# They only see their floatie and light on their character otherwise once they take one, and their back once they turn it around
func _try(piece: String) -> void:
	if piece == _tries: return
	if _tries == "floatie": Ui.game.try_floatie(false)
	if _tries == "light": Ui.game.try_light(false)
	if _tries == "back": Ui.game.look_behind(false)
	_tries = piece
	if piece == "floatie": Ui.game.try_floatie(true)
	if piece == "light": Ui.game.try_light(true)
	if piece == "back": Ui.game.look_behind(true)

func _open(tab: String, piece: String) -> void:
	_tab = tab
	_piece = piece
	_try(piece if tab == OUTFIT else "")
	rerender()

# Changes one part of the look
static func _changer(part: String) -> Callable: return func(value: String) -> void: Ui.game.change_look({ part: value })

static func _swatches(label: String, paints: Dictionary, part: String, is_off := false) -> Dictionary: return Picks.swatches(label, paints, UiState.the.look[part], _changer(part), is_off)
static func _words(label: String, names: Dictionary, part: String, is_off := false, columns := 3) -> Dictionary: return Picks.words(label, names, UiState.the.look[part], _changer(part), is_off, columns)

# What it's made of, its color, what's printed on it, and the color of that
static func _cloth(part: String, names: Dictionary, on_pick: Callable, can_print: bool) -> Array:
	var look := UiState.the.look
	var kind: String = look[part]
	var has_mark: bool = can_print and look[part + "Pattern"] != "plain" or kind in LookNames.MARKED
	return [
		Picks.words("Wearing", names, kind, on_pick),
		_swatches("Color", LookNames.CLOTHS, part + "Color", kind == "none"),
		_words("Print", LookNames.CLOTH_PATTERNS, part + "Pattern", not can_print),
		_swatches("Print color", LookNames.CLOTHS, part + "Mark", not has_mark),
	]

func _outfit() -> Array:
	var look := UiState.the.look
	var pieces: Array = []
	match _piece:
		"hat": pieces = _cloth("hat", LookNames.HATS, Ui.game.set_hat, look.hat in LookNames.PRINTED_HATS)
		"glasses": pieces = [
			Picks.words("Wearing", LookNames.GLASSES, look.glasses, Ui.game.set_glasses),
			_swatches("Color", LookNames.CLOTHS, "glassesColor", look.glasses == "none"),
		]
		"face": pieces = [
			Picks.words("Wearing", LookNames.FACES, look.face, Ui.game.set_face),
			_swatches("Color", LookNames.CLOTHS, "faceColor", look.face == "none"),
		]
		"neck": pieces = _cloth("neck", LookNames.NECKS, _changer("neck"), look.neck != "none")
		"clothes": pieces = _cloth("clothes", LookNames.CLOTHES, Ui.game.set_clothes, look.clothes != "none")
		"back": pieces = _cloth("back", LookNames.BACKS, Ui.game.set_back, look.back != "none")
		"floatie": pieces = [_swatches("Color", LookNames.CLOTHS, "floatie")]
		"light": pieces = [_words("Holding", LookNames.LIGHTS, "light", false, 2), _swatches("Color", LookNames.CLOTHS, "lightColor")]
	return [Picks.words("Piece", PIECES, _piece, func(piece: String) -> void: _open(OUTFIT, piece)), pieces]

func render() -> Variant:
	var look := UiState.the.look
	# A bunny has two of them, in the middle
	var mouths: Dictionary = LookNames.MOUTHS.merged({ fang = "Teeth" }, true) if look.species == "bunny" else LookNames.MOUTHS
	var content: Array
	match _tab:
		"Coat": content = [
			Picks.animals("Animal", look.species, Ui.game.set_species),
			_swatches("Color", LookNames.COATS, "coat"),
			_words("Pattern", LookNames.PATTERNS, "pattern", false, 4),
			_swatches("Pattern color", LookNames.COATS, "mark", look.pattern == "plain"),
			_swatches("Ears and toe beans", LookNames.NOSES, "beans"),
		]
		"Eyes": content = [
			_words("Shape", LookNames.EYE_SHAPES, "eyeShape"),
			Picks.swatches("Color", LookNames.EYES, look.eyes, Ui.game.set_eyes),
			_swatches("Other eye", LookNames.EYES, "otherEye"),
			_words("Lashes", LookNames.LASHES, "lashes"),
			_words("Brows", LookNames.BROWS, "brows"),
		]
		"Face": content = [
			_swatches("Nose", LookNames.NOSES, "nose"),
			_words("Mouth", mouths, "mouth"),
			_words("Cheeks", LookNames.CHEEKS, "cheeks"),
			_swatches("Cheek color", LookNames.BLUSHES, "blush", look.cheeks == "none"),
			_words("Whiskers", LookNames.WHISKERS, "whiskers"),
		]
		_: content = _outfit()
	var panels := ["Coat", "Eyes", "Face", OUTFIT].map(func(name: String) -> Array: return [name, content if name == _tab else null])
	return Tabs.of(panels, _tab, func(name: String) -> void: _open(name, _piece), 16, true)
