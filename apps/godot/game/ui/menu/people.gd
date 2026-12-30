class_name People
# Rows with someone in them, for all lists of players, friends and the like

const PICTURE := 40.0
const BLOCK_QUESTION := "Block {name}? They can't come to your camp, talk to you, pat or hug you, or ask to be friends then. They aren't told."
const ROLES := { moderator = { name = "Game moderator, for the whole game", called = "game moderator", icon = &"shield" }, developer = { name = "Developer, for the whole game", called = "developer", icon = &"shield-check" } }

# What someone looks like, by any id they go by, as others may have the same name. Empty if nobody knows.
static func look_of(id: String) -> Dictionary:
	var state := UiState.the
	if state.players.has(id): return state.players[id].look
	for kind: String in ["friends", "asking", "asked", "blocked"]: for one: Dictionary in state.friends.get(kind, []): if one.id == id and one.look: return one.look
	for one: Dictionary in state.party.get("members", []) + state.party_invites: if one.id == id: return one.look
	return {}

# `one` has a name and a look. `more` may have a `mark` beside the name, their `status`, `buttons` at the end and what's `below`.
static func row(one: Dictionary, more := {}) -> Dictionary:
	var status: String = more.get(&"status", "")
	return Rows.inset(H.column([
		H.row([
			LookPicture.of(one.get("look"), PICTURE),
			H.column([
				UiSnug.of(name_of(one.name), more.get(&"mark")),
				H.text(status, &"Muted") if status else null,
			], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
			more.get(&"buttons"),
		], 12, { &"custom_minimum_size": Vector2(0, PICTURE) }),
		more.get(&"below"),
	]))

# As wide as it is, with whatever is beside it right next to it, until there's no more room
static func name_of(name: String, kind := &"BoldLarge") -> Dictionary:
	return H.label(name, kind, { &"size_flags_horizontal": H.FILL, &"text_overrun_behavior": TextServer.OVERRUN_TRIM_ELLIPSIS })

static func badge(icon: StringName, words: String, color := &"primary") -> Dictionary:
	return H.icon(icon, 16, color, { &"tooltip_text": words, &"mouse_filter": Control.MOUSE_FILTER_PASS, &"accessibility_name": words })

# Shows who really looks after the whole game, as anyone can call themselves that: a blue shield
static func role_badge(role: Variant) -> Variant:
	return badge(ROLES[role].icon, ROLES[role].name, &"name-blue") if role else null

# Shows whom the owner of this camp has picked to help with it: a green tent, which is nothing like the shield
static func camp_badge() -> Dictionary: return badge(&"tent", "Camp moderator, only at this camp", &"name-green")

# Shows which camp is the game's own, as every other one can have the same name
static func official_badge() -> Dictionary: return badge(&"badge-check", "The official camp of Pawfire", &"name-blue")

# With an icon, as all buttons with words have: the same one for the same thing everywhere, also in the wheel
static func small(icon: StringName, words: String, on_press: Callable, more := {}) -> Dictionary:
	return H.button(words, more.get(&"kind", &"Outline"), on_press, { &"icon": icon, &"least": Vector2(0, 32), &"size_flags_horizontal": more.get(&"flags", H.FILL), &"is_off": more.get(&"is_off", false), &"size_flags_vertical": H.MIDDLE, &"size_flags_stretch_ratio": words.length() + 5.0, &"accessibility_name": more.get(&"label", words), &"is_rash": more.get(&"is_rash", false) })

# For the end of a row. `label` is what it does to whom, for those who can't see the row.
static func short(icon: StringName, words: String, on_press: Callable, is_off := false, label := words, is_rash := false) -> Dictionary: return small(icon, words, on_press, { &"flags": 0, &"is_off": is_off, &"label": label, &"is_rash": is_rash })

static func more_button(name: String, on_press: Callable) -> Dictionary:
	return H.button("", &"IconButton", on_press, { &"icon": &"ellipsis", &"tooltip_text": "More", &"accessibility_name": "More about " + name })

# Two next to each other, and the last one as wide as both if it's alone there. All that aren't null.
static func buttons(all: Array) -> Variant:
	var shown := all.filter(func(one: Variant) -> bool: return one != null)
	var rows := []
	for i in range(0, shown.size(), 2): rows.append(H.row(shown.slice(i, i + 2).map(func(one: Dictionary) -> Dictionary: return _even(one))))
	return H.column(rows) if rows else null

static func _even(one: Dictionary) -> Dictionary:
	one.set[&"custom_minimum_size"] = Vector2(1, 0)
	one.set[&"size_flags_stretch_ratio"] = 1.0
	return one

# In place of a list with nobody in it
static func nobody(words: String) -> Dictionary: return Rows.inset(H.text(words, &"Muted"))

# A few of them, or nothing at all
static func section(title: String, rows: Array) -> Variant: return Rows.group(title, rows) if rows else null

# Asks once more, in place of what was clicked, which it's usually higher than
static func sure(question: String, icon: StringName, action: String, on_yes: Callable, on_no: Callable) -> Dictionary:
	return H.made(H.column([H.text(question), buttons([small(&"x", "Cancel", on_no), small(icon, action, on_yes, { &"kind": &"Danger" })])]), _show_all)

# Scrolls to all of it, and goes on with its first button for whoever has no mouse
static func _show_all(asked: Control) -> void:
	# Until everything has its place
	const SETTLES := 2
	var tree := asked.get_tree()
	for i in SETTLES: await tree.process_frame
	if not is_instance_valid(asked) or not asked.is_visible_in_tree(): return
	if Ui.device != &"touch" and not asked.get_viewport().gui_get_focus_owner(): Menu.first_in(asked).grab_focus(Ui.device != &"pad")
	UiScroll.bring_into_view(asked)

static func block_question(name: String) -> String: return BLOCK_QUESTION.replace("{name}", name)

# How loud someone's voice is, only for the player
static func volume(id: String, name: String) -> Dictionary:
	var now := Ui.game.volume_of(id)
	return H.row([
		H.icon(&"volume-2", 16, &"muted-foreground"),
		Rows.slider("Volume of " + name, now, VoiceLimits.PLAYER, func(to: float) -> void: Ui.game.set_volume(id, roundi(to))),
		H.label("%d%%" % now, &"MutedNumber", { &"custom_minimum_size": Vector2(40, 0), &"horizontal_alignment": HORIZONTAL_ALIGNMENT_RIGHT }),
	], 12, { &"custom_minimum_size": Vector2(0, 32), &"tooltip_text": "How loud their voice is for you" })
