extends "res://tests/checks.gd"
# What browsers get first, and what later: that nothing is in both or in neither, and that the game doesn't need any of the rest of
# it before `Later` has it

const PRESETS := "res://export_presets.cfg"
const PUBLISHED := "Web"

func run() -> void:
	var presets := ConfigFile.new()
	is_equal(presets.load(PRESETS), OK, "the presets can be read")
	for section in presets.get_sections():
		if presets.get_value(section, "name", "") != PUBLISHED: continue
		var left_out: PackedStringArray = str(presets.get_value(section, "exclude_filter")).split(",")
		is_true("tests/*" in left_out, "nobody has to load the tests")
		for pack in Later.PACKS:
			is_true(Later.files(pack).size() > 0, "%s has something in it" % pack)
			for path in Later.files(pack):
				is_true(ResourceLoader.exists(path), "%s is there" % path)
				is_true(left_out.has(_filter_of(path)) or left_out.has(_filter_of(path.get_base_dir()) + "/*"), "%s isn't in the first pack too" % path)
		for filter in left_out:
			if not filter.begins_with("made/"): continue
			is_true(_is_later(filter), "%s comes later" % filter)

static func _filter_of(path: String) -> String: return path.trim_prefix("res://")

static func _is_later(filter: String) -> bool:
	for pack in Later.PACKS:
		for path in Later.files(pack): if _filter_of(path).match(filter): return true
	return false
