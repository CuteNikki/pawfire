extends "res://tests/checks.gd"
# The characters there are to start with: made/ui/presets.gd

const EACH := 28

func run() -> void:
	var session := Session.new(Storage.new("user://test-presets"), "http://127.0.0.1:1")
	# Someone who wears one of everything, so whatever a preset forgets would stay
	var dressed: Dictionary = Looks.random_look(PawRandom.new(3).next).merged({ hat = "crown", glasses = "stars", face = "foxmask", neck = "scarf", clothes = "dragon", back = "cape", light = "torch" }, true)
	is_equal(Presets.ALL.keys(), Array(Looks.SPECIES), "there are some for every animal")
	for species: String in Presets.ALL:
		var all: Array = Presets.ALL[species]
		is_equal(all.size(), EACH, "as many for a %s as for the others" % species)
		var names := {}
		for i in all.size():
			var name: String = all[i].name
			var look: Dictionary = all[i].look
			is_true(not names.has(name), "%s is there once for a %s" % [name, species])
			names[name] = true
			for k in i: is_true(not Looks.is_same_look(look, all[k].look), "%s doesn't look like %s" % [name, all[k].name])
			is_equal(look.species, species, "%s is a %s" % [name, species])
			is_equal(Looks.parse_look(look), look, "%s is a whole look" % name)
			is_equal(Looks.fitting(look), look, "%s wears what goes together" % name)
			session.look = dressed
			session.wardrobe.change(look)
			is_equal(session.look, look, "picking %s leaves nothing of what someone wore before" % name)
			var older := Looks.older_look(look)
			is_equal(Looks.older_look(older), older, "%s can be shown to servers from before" % name)
	session.free()
	for i in 50:
		var stranger := Storage.new("user://nobody%d" % i).stranger
		is_true(Presets.ALL[stranger.species].any(func(one: Dictionary) -> bool: return one.look == stranger), "someone new is one of them")
