extends "res://tests/checks.gd"
# Settings that somebody has from the first Pawfire, as they are in their browser, and what they were there

func run() -> void:
	var from_there: Dictionary = kept("first-pawfire")
	is_equal(OldSettings.translate(null), null, "nothing")
	is_equal(OldSettings.translate("no"), null, "or something else")
	is_equal(OldSettings.find(func(_key: String) -> Variant: return "{oh no"), null, "or something that can't be read")
	is_equal(Settings.read(OldSettings.translate({})), Settings.usual, "none of them")
	for one: Dictionary in from_there.settings: _is_as_it_was(one)
	for code: String in from_there.codes: is_true(Keys.is_free(OldSettings.key_of(code)), "%s is a key here" % code)
	is_equal(OldSettings.key_of("Escape"), 0, "Escape isn't")

func _is_as_it_was(one: Dictionary) -> void:
	var mine := Settings.read(OldSettings.find(func(key: String) -> Variant: return one.saved.get(key)))
	for name: String in one.reads:
		var setting := StringName(name.to_snake_case())
		var what := "%s: %s" % [one.about, name]
		var was: Variant = one.reads[name]
		is_true(Settings.OPTIONS.has(setting), "%s is still there" % what)
		# How much there was to draw went along with how well that one ran, unless they chose it
		if setting in Settings.GRAPHICS and one.reads.autoQuality: is_equal(mine[setting], Settings.usual[setting], what)
		elif setting == &"silenced": is_equal(mine[setting].map(func(kind: StringName) -> String: return String(kind)), was, what)
		elif setting == &"keys": _has_keys(mine[setting], was, what)
		else: is_equal(str(mine[setting]), str(int(was) if was is float else was), what)

# Those that there were. Whatever is new gets one that's left over.
func _has_keys(mine: Dictionary, was: Dictionary, what: String) -> void:
	for action: String in was: is_equal(mine[StringName(action)], OldSettings.key_of(was[action]), "%s for %s" % [what, action])
	var used := mine.values()
	is_true(used.all(func(key: int) -> bool: return used.count(key) == 1), "%s: each for one thing only" % what)
