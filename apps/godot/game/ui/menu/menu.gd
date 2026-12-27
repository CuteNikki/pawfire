class_name Menu
extends UiView
# The menu that the game opens with, next to the player's character, and the one that Escape opens while playing. Both lead to the
# same pages, and going back leads from those to the list.
#   list, character, catches, camp, map, camps, new-camp, own-camp, friends, party, moderation, settings, account

# Where going back leads from a page, unless it's the list
const BEFORE := { &"list": &"", &"new-camp": &"camps" }
const TITLES := {
	&"catches": "Catches", &"map": "Map", &"new-camp": "Your camp", &"own-camp": "Your camp", &"friends": "Friends", &"party": "Party",
	&"moderation": "Moderation", &"settings": "Settings", &"account": "Account", &"character": "Character",
}
# How wide they get while playing, and which are always as high as they can be, for tabs to stay where they are
const WIDTHS := { &"list": 416, &"catches": 768, &"camps": 448, &"friends": 448, &"party": 448, &"camp": 672, &"new-camp": 672, &"own-camp": 672, &"moderation": 672, &"settings": 672, &"character": 384, &"map": 768 }
const USUAL_WIDTH := 512
const TALL := [&"new-camp", &"own-camp", &"moderation", &"settings"]
const MOST_TALL := 760
# The menu that the game opens with
const HOME := Vector2(416, 736)
const GAP := 12
# How far it is from the left there, as a part of the screen
const ASIDE := 0.08
# What the character needs above its page
const CHARACTER_HIGH := 0.7

signal page_changed(page: StringName)

# Empty while there's no menu. In the one that the game opens with that is the list.
var page := &"":
	set(next):
		if page == next: return
		var is_open := next != &""
		if (page != &"") != is_open:
			Ui.game.set_menu_open(is_open)
			Ui.sound(&"open" if is_open else &"close")
		if is_open: Ui.lend_cursor(self)
		else: Ui.give_back_cursor(self)
		page = next
		rerender()
		page_changed.emit(next)
# They were on their way to a camp, but have to say who they are first
var is_introducing := false
# Whether the map was opened by its key, so that there's no menu to go back to
var is_map_only := false
# Which page they were on, to go on from its entry
var _left := &""
var _was_shown := &"none"

func mounted() -> void:
	watch(&"phase", &"account", &"target", &"camps", &"error", &"is_unsupported", &"my_name", &"look", &"friends", &"party", &"party_invites", &"catches", &"person", &"players", &"camp", &"reports", &"is_moving", &"has_sign_in_failed")
	watch_screen()
	watch_settings(&"keys", &"show_keys")
	UiState.the.changed.connect(_follow_phase)
	if UiState.the.has_sign_in_failed: page = &"account"

func _is_home() -> bool: return UiState.the.is_in_menu()

# Whoever arrives at a camp wants to see that, and whoever leaves it gets to the first page
var _was_home := true
func _follow_phase(what: StringName) -> void:
	if what != &"phase" or _was_home == _is_home(): return
	_was_home = _is_home()
	is_introducing = false
	page = &""

# --- Going from page to page

func show_page(next: StringName) -> void:
	# Whatever went wrong before has been read by then
	UiState.the.change({ &"error": "" })
	is_introducing = false
	_left = page if next == &"list" or next == &"" else &""
	page = &"" if next == &"list" and _is_home() else next

func close() -> void:
	is_map_only = false
	show_page(&"")

func back() -> void:
	if is_map_only and page == &"map": close()
	else: show_page(BEFORE.get(page, &"list"))

func open_map() -> void:
	is_map_only = true
	show_page(&"map")

func _input(event: InputEvent) -> void:
	if UiPopover.opened or UiState.the.asking: return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	if event.is_action_pressed(&"ui_cancel") and page != &"":
		get_viewport().set_input_as_handled()
		back()
	elif event is InputEventKey and event.pressed and not event.echo and not typing and page in [&"list", &"map"] and Keys.code_of(event) == Keys.of(&"map"):
		get_viewport().set_input_as_handled()
		if page == &"map": close()
		else: show_page(&"map")

# --- What's on them

func render() -> Variant:
	if page == &"" and not _is_home(): return null
	_focus_soon.call_deferred()
	return [_logo() if page == &"" and Ui.is_narrow() else null, _home() if page == &"" else null, _sheet() if page != &"" else null]

# There's no room for it in the menu on a phone
func _logo() -> Dictionary:
	return H.keyed(&"logo", H.room(Vector4(0, Ui.safe.y + GAP, 0, 0), H.of(TextureRect, {
		&"texture": UiIcon.logo(&"logo"), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 48), &"size_flags_vertical": 0, &"mouse_filter": MOUSE_FILTER_IGNORE,
	})))

# The menu that the game opens with is always in the same place
func _frame(key: Variant, inner: Dictionary, set_on := {}) -> Dictionary:
	var narrow := Ui.is_narrow()
	var side := maxf(Ui.size.x * ASIDE, Ui.safe.x)
	var edges := Ui.safe + Vector4(GAP, GAP, GAP, GAP) if narrow else Vector4(side, GAP, GAP, GAP)
	return H.keyed(key, H.of(UiSheet, {
		&"edges": edges, &"most": Vector2(4096, 4096) if narrow else HOME, &"place": Vector2(0, 1 if narrow else 0.5), &"is_tall": not narrow,
	}.merged(set_on, true), H.panel(&"Menu", inner), { &"placed": _make_room }))

func _home() -> Dictionary:
	return _frame(&"home", H.column([
		H.of(TextureRect, { &"texture": UiIcon.logo(&"logo-dark" if Ui.is_dark else &"logo"), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 64 if Ui.size.y >= MenuEntries.ROOMY else 48 if not Ui.is_small() else 36) }) if not Ui.is_narrow() else null,
		UiScroll.beside_bar(H.view(HomeList, { &"open": show_page, &"join": join }, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL })),
	], 12 if Ui.is_small() else 20))

func _sheet() -> Array:
	var content := H.column([_heading() if page != &"list" else null, _page()], 12 if Ui.is_small() else 20)
	if _is_home(): return [_frame(page, content, { &"most": Vector2(4096, Ui.size.y * CHARACTER_HIGH) } if page == &"character" and Ui.is_narrow() else {})]
	if page == &"character":
		var narrow := Ui.is_narrow()
		return [_frame(page, content, { &"edges": Ui.safe + Vector4(GAP, GAP, GAP, GAP) * (1 if narrow else 2), &"most": Vector2(4096, Ui.size.y * CHARACTER_HIGH) if narrow else Vector2(WIDTHS[page], MOST_TALL), &"is_tall": true })]
	var edge := 8.0 if Ui.is_small() else 24.0
	var width: float = WIDTHS.get(page, USUAL_WIDTH)
	if page == &"list" and Ui.size.y < MenuEntries.ROOMY: width = 576
	# All of the map is in sight
	if page == &"map": width = minf(width, Ui.size.y - 64)
	return [
		H.keyed(&"shade", H.of(ColorRect, { &"color": Color(0, 0, 0, 0.5) }, null, { &"gui_input": _close_beside })),
		H.keyed(page, H.of(UiSheet, { &"edges": Ui.safe + Vector4(edge, edge, edge, edge), &"most": Vector2(width, MOST_TALL if page in TALL else 4096), &"is_tall": page in TALL }, H.panel(&"Menu", content))),
	]

func _close_beside(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed: close()

func _heading() -> Dictionary:
	var title: String = TITLES.get(page, "")
	var here: String = UiState.the.about().get("name", "")
	if page == &"camp": title = here if here else "Camp"
	if page == &"camps": title = "Camps" if _is_home() else "Other camps"
	return H.row([
		H.button("", &"IconButton", back, { &"icon": &"arrow-left", &"tooltip_text": "Back", &"least": Vector2(32, 32), &"accessibility_name": "Back" }),
		H.label(title, &"Title", { &"size_flags_horizontal": H.FILL }),
		H.view(CollectionCount) if page == &"catches" else null,
		H.button("", &"IconButton", close, { &"icon": &"x", &"tooltip_text": "Close", &"least": Vector2(32, 32), &"accessibility_name": "Close" }) if not _is_home() else null,
	], 8)

func _page() -> Variant:
	var fills := { &"size_flags_vertical": H.FILL }
	match page:
		&"list": return H.view(GameList, { &"open": show_page, &"close": close }, fills)
		&"character": return H.view(CharacterPage, { &"is_home": _is_home(), &"is_introducing": is_introducing, &"join": func() -> void: Ui.game.join(UiState.the.target) }, fills)
		&"camps": return H.view(CampList, { &"join": join, &"make": show_page.bind(&"new-camp") if not _is_home() else Callable() }, fills)
		&"settings": return H.view(SettingsPage, {}, fills)
		&"account": return UiScroll.around(H.view(AccountPage))
		&"catches": return H.view(CatchesPage, {}, fills)
		&"map": return H.of(MapPage)
		&"camp": return H.view(CampPage, {}, fills)
		&"new-camp": return H.view(NewCamp, { &"join": join }, fills)
		&"own-camp": return H.view(OwnCamp, { &"join": join }, fills)
		&"friends": return H.view(FriendsPage, { &"join": join, &"write": close }, fills)
		&"party": return H.view(PartyPage, { &"join": join, &"write": close, &"introduce": show_page.bind(&"character") }, fills)
		&"moderation": return H.view(ModerationPage, { &"go": close }, fills)
	return null

# --- Joining

func join(target: Dictionary) -> void:
	if not _is_home():
		Ui.game.move(target)
		return
	if UiState.the.called():
		Ui.game.join(target)
		return
	Ui.game.set_target(target)
	show_page(&"character")
	is_introducing = true
	rerender()

# --- The character and the keys

func _make_room(rect: Rect2) -> void:
	if not _is_home() and page != &"character": return
	const FULL_WIDTH := 0.6
	var logo := 60.0 if page == &"" and Ui.is_narrow() else 0.0
	if rect.size.x < Ui.size.x * FULL_WIDTH: Ui.game.set_menu_size(rect.end.x, 0, 0)
	else: Ui.game.set_menu_size(0, Ui.size.y - rect.position.y, logo)

# Whoever has no mouse goes on from the first thing on a page, or from the entry that led to the one they were on
func _focus_soon() -> void:
	if _was_shown == page: return
	_was_shown = page
	await get_tree().process_frame
	if not is_inside_tree(): return
	var from := find_button(self, _left) if _left else null
	if from == null: from = find_button(self)
	if from and Ui.device != &"touch": from.grab_focus(Ui.device != &"pad")
	_left = &""

# The first one, or the one with this mark
static func find_button(node: Node, mark := &"") -> UiButton:
	if node is UiButton and not node.disabled and (node.mark == mark or not mark and node.accessibility_name not in ["Back", "Close"]): return node
	for child in node.get_children():
		var found := find_button(child, mark)
		if found: return found
	return null
