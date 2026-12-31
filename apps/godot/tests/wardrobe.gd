extends "res://tests/checks.gd"
# Whatever the player wears again has the colors they gave it, also on another day

const FOLDER := "user://test-wardrobe"

var session: Session

func run() -> void:
	_clear()
	_open()
	session.update({ look = Looks.known_look({}) })
	var wardrobe := session.wardrobe
	wardrobe.set_hat("witch")
	is_equal(session.look.hatColor, Looks.HAT_COLORS.witch.hatColor, "a new one has its usual color")
	wardrobe.change({ hatColor = "#a6dcc0", hatPattern = "dots", hatMark = "sun" })
	wardrobe.set_clothes("shirt")
	wardrobe.change({ clothesMark = "coal" })
	wardrobe.set_glasses("stars")
	wardrobe.change({ glassesColor = "pine" })
	wardrobe.set_back("cape")
	wardrobe.change({ backColor = "chalk" })
	wardrobe.change({ coat = "slate" })
	_wear_others()
	_wears_them_again("the same day")
	_wear_others()
	session.free()
	_open()
	_wears_them_again("the next time")
	# It covers the eyes and leaves no room for the hat either
	session.wardrobe.set_face("snorkel")
	session.wardrobe.change({ faceColor = "plum" })
	is_equal([session.look.hat, session.look.glasses], ["none", "none"], "a snorkel takes off both")
	session.free()
	_open()
	_wears_them_again("after something else took them off")
	session.wardrobe.set_face("snorkel")
	is_equal(session.look.faceColor, "plum", "and the snorkel is as it was")
	session.free()
	for broken: Variant in [[], "no", { hat = 3, clothes = { shirt = 1, cloak = {} } }, { hat = { witch = { hatColor = "mauve", hatPattern = "plain", hatMark = "coal" }, party = { hatColor = "sun" }, none = {} } }]:
		Storage.new(FOLDER).write(Storage.COLORS, broken)
		_open()
		for hat: String in ["party", "witch"]:
			session.wardrobe.set_hat(hat)
			is_equal(session.look.hatColor, Looks.HAT_COLORS[hat].hatColor, "with %s saved, a %s hat has its usual color" % [broken, hat])
			session.look = Looks.known_look({})
		session.free()
	_clear()

func _open() -> void: session = Session.new(Storage.new(FOLDER), "http://127.0.0.1:1")

func _wear_others() -> void:
	session.wardrobe.set_hat("crown")
	session.wardrobe.set_clothes("none")
	session.wardrobe.set_glasses("round")
	session.wardrobe.set_back("wings")
	session.wardrobe.set_species("fox")

func _wears_them_again(when: String) -> void:
	session.wardrobe.set_hat("witch")
	is_equal([session.look.hatColor, session.look.hatPattern, session.look.hatMark], ["#a6dcc0", "dots", "sun"], "%s: the hat" % when)
	session.wardrobe.set_clothes("shirt")
	is_equal([session.look.clothesColor, session.look.clothesMark], ["lagoon", "coal"], "%s: the print of the shirt" % when)
	session.wardrobe.set_glasses("stars")
	is_equal(session.look.glassesColor, "pine", "%s: the glasses" % when)
	session.wardrobe.set_back("cape")
	is_equal(session.look.backColor, "chalk", "%s: the cape" % when)
	session.wardrobe.set_species("cat")
	is_equal(session.look.coat, "slate", "%s: the fur" % when)

func _clear() -> void:
	for file in DirAccess.get_files_at(FOLDER): DirAccess.remove_absolute(FOLDER.path_join(file))
