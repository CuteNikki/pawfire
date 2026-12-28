extends "res://tests/checks.gd"
# Settings that somebody has from the first Pawfire. What's expected comes from tools/compare/old-settings.ts.

func run() -> void:
	var cases: Dictionary = expected("old-settings")
	is_equal(OldSettings.translate(null), null, "nothing")
	is_equal(OldSettings.translate("no"), null, "or something else")
	is_equal(Settings.read(OldSettings.translate({})), Settings.usual, "none of them")
	is_equal(Settings.read(OldSettings.translate(cases.usual)), Settings.usual, "the usual ones stay the usual ones")
	var changed := Settings.read(OldSettings.translate(cases.changed))
	for name: String in cases.changed:
		var mine := StringName(name.to_snake_case())
		is_true(Settings.OPTIONS.has(mine), "%s is still there" % name)
		if mine == &"silenced": is_equal(changed[mine].map(func(kind: StringName) -> String: return String(kind)), cases.changed[name], "silenced sounds")
		elif mine != &"keys": is_equal(str(changed[mine]), str(int(cases.changed[name]) if cases.changed[name] is float else cases.changed[name]), "%s as it was" % name)
	is_equal(changed[&"keys"], Keys.USUAL.merged({ &"forward": KEY_Z, &"jump": KEY_KP_ENTER, &"map": KEY_LESS, &"chat": KEY_T, &"light": changed[&"keys"][&"light"] }, true), "keys, too")
	var used: Array = changed[&"keys"].values()
	is_true(used.all(func(key: int) -> bool: return used.count(key) == 1), "each for one thing only")
	for code: String in cases.codes: is_true(Keys.is_free(OldSettings.key_of(code)), "%s is a key here" % code)
	is_equal(OldSettings.key_of("Escape"), 0, "Escape isn't")
	is_equal(Settings.read(OldSettings.translate(cases.changed.merged({ autoQuality = true }, true)))[&"shadows"], Settings.usual[&"shadows"], "what went up and down by itself doesn't count")
