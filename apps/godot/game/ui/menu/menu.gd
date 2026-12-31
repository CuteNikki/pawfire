class_name Menu
extends UiView
# The menu that the game opens with, next to the player's character, and the one that Escape opens while playing. Both lead to the
# same pages, and going back leads from those to the list.
#   list, character, catches, camp, map, camps, new-camp, own-camp, friends, party, moderation, settings, account

# Where going back leads from a page, unless it's the list
const BEFORE := { &"list": &"", &"new-camp": &"camps" }
const TITLES := {
	&"catches": "Catches", &"map": "Map", &"new-camp": "Your camp", &"own-camp": "Your camp", &"friends": "Friends", &"party": "Party",
	&"moderation": "Game moderation", &"settings": "Settings", &"account": "Account", &"character": "Character",
}
# How wide they get while playing, and which are always as high as they can be, for tabs to stay where they are
const WIDTHS := { &"list": 416, &"catches": 768, &"camps": 448, &"friends": 448, &"party": 448, &"camp": 672, &"new-camp": 672, &"own-camp": 672, &"moderation": 672, &"settings": 672, &"character": 384, &"map": 768 }
const USUAL_WIDTH := 384
# The mark of what goes to a camp from the menu that the game opens with
const PLAY := &"play"
# What leads out of a page, by what it's called for those who can't see it
const WAYS_OUT: Array[String] = ["Back", "Close"]
const TALL := [&"new-camp", &"own-camp", &"camp", &"moderation", &"settings"]
const MOST_TALL := 760
const CHARACTER_TALL := 688
# The menu that the game opens with
const HOME := Vector2(416, 736)
const GAP := 12
# How much darker the world gets behind the menu while playing
const SHADE := 0.15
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
# Whether it came by itself, over someone who was typing or walking. The keys they are still pressing aren't for it, so nothing has the
# focus before they press an arrow or Tab: see KeyFocus.
var is_unasked := false
# Keeps the world from being drawn where the menu covers it
var _behind := BehindMenu.new()
# Which page they were on, to go on from its entry
var _left := &""

func mounted() -> void:
	watch(&"phase", &"account", &"target", &"camps", &"error", &"is_unsupported", &"my_name", &"look", &"friends", &"party", &"party_invites", &"catches", &"person", &"players", &"camp", &"reports", &"is_moving", &"has_sign_in_failed")
	watch_screen()
	watch_settings(&"keys", &"show_keys")
	UiState.the.changed.connect(_follow_phase)
	UiState.the.changed.connect(_follow_account)
	add_child(_behind)
	visibility_changed.connect(func() -> void: if not is_visible_in_tree(): _behind.cover(Rect2()))
	_was_signed_in = UiState.the.is_signed_in()
	if UiState.the.has_sign_in_failed: page = &"account"

func _is_home() -> bool: return UiState.the.is_in_menu()

# Those who can't change anything there only see a few words
static func _is_tall(which: StringName) -> bool:
	var state := UiState.the
	if which == &"camp": return state.camp.get("mayChange", false) or state.camp_rank() != ""
	return which in TALL and not (which in [&"new-camp", &"own-camp"] and state.is_guest())

# Whoever arrives at a camp wants to see that, and whoever leaves it gets to the first page
var _was_home := true
func _follow_phase(what: StringName) -> void:
	if what != &"phase" or _was_home == _is_home(): return
	_was_home = _is_home()
	is_introducing = false
	is_unasked = _is_home() and (is_unasked or page == &"")
	page = &""

# The button to sign out is gone then, and nobody signs in again by pressing the same key a few more times
var _was_signed_in := false
func _follow_account(what: StringName) -> void:
	if what != &"account": return
	var is_out := _was_signed_in and UiState.the.is_guest()
	_was_signed_in = UiState.the.is_signed_in()
	if not is_out or page == &"" and not _is_home(): return
	is_unasked = true
	var on := get_viewport().gui_get_focus_owner()
	if on and is_ancestor_of(on): on.release_focus()

# --- Going from page to page

func show_page(next: StringName) -> void:
	# Whatever went wrong before has been read by then
	UiState.the.change({ &"error": "" })
	var led := PLAY if is_introducing else page
	is_introducing = false
	is_unasked = false
	_left = led if next in [&"list", &"", BEFORE.get(page, &"list")] else &""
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
	if page != &"" and Ui.goes_back(event, self):
		get_viewport().set_input_as_handled()
		back()
	elif event is InputEventKey and event.pressed and not event.echo and not typing and page in [&"list", &"map"] and Keys.code_of(event) == Keys.of(&"map"):
		get_viewport().set_input_as_handled()
		if page == &"map": close()
		else: show_page(&"map")

# --- What's on them

# These two stay once they were made, and are made before anyone opens them, as they are the ones that are opened the most and the
# ones with the most in them: see UiKept
const KEPT: Array[StringName] = [&"list", &"settings"]

func render() -> Variant:
	var is_home := _is_home()
	var key := func(which: StringName) -> String: return "%s at home" % which if is_home else String(which)
	var pages := { &"shown": key.call(page) if page or is_home else null, &"page": _all_of(page), &"keeps": [], &"ahead": {} }
	for which in KEPT:
		if is_home and which == &"list": which = &""
		pages.keeps.append(key.call(which))
		pages.ahead[pages.keeps[-1]] = _all_of.bind(which)
	return H.of(UiKept, { &"pages": pages }, null, { &"turned": _turned })

func _turned(_key: Variant) -> void:
	# Whatever comes next can be seen through at first
	_behind.cover(Rect2())
	_focus_soon()

func _all_of(which: StringName) -> Array:
	if which != &"": return _sheet(which)
	return [_logo() if Ui.is_narrow() else null, _home()] if _is_home() else []

# There's no room for it in the menu on a phone
func _logo() -> Dictionary:
	return H.keyed(&"logo", H.room(Vector4(0, Ui.safe.y + GAP, 0, 0), H.of(TextureRect, {
		&"texture": UiIcon.logo(), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 52), &"size_flags_vertical": 0, &"mouse_filter": MOUSE_FILTER_IGNORE,
	})))

# The menu that the game opens with is as high as what's in it, but for pages that change a lot
func _frame(which: StringName, inner: Dictionary, set_on := {}, kind := &"MenuHome") -> Dictionary:
	var narrow := Ui.is_narrow()
	var side := maxf(Ui.size.x * ASIDE, Ui.safe.x)
	var edges := Ui.safe + Vector4(GAP, GAP, GAP, GAP) if narrow else Vector4(side, GAP, GAP, GAP)
	# On a phone on its side, the character keeps the other half
	if Ui.is_flat(): side = maxf(GAP, Ui.safe.x)
	var most := Vector2(4096, 4096) if narrow else Vector2(minf(HOME.x, Ui.size.x * 0.54), HOME.y) if Ui.is_flat() else HOME
	return H.keyed(&"sheet", H.of(UiSheet, {
		&"edges": edges, &"most": most, &"place": Vector2(0, 1 if narrow else 0.5), &"is_tall": not narrow and (_is_tall(which) or which == &"character"),
	}.merged(set_on, true), H.panel(kind, inner), { &"placed": _make_room, &"covers": _behind.cover }))

# As high as its list needs, for whoever looks after the whole game to have all of it in sight
func _home() -> Dictionary:
	return _frame(&"", H.column([
		H.of(TextureRect, { &"texture": UiIcon.logo(), &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, &"custom_minimum_size": Vector2(0, 40 if Ui.is_small() else 52 if Ui.is_short() else 70) }) if not Ui.is_narrow() else null,
		UiScroll.beside_bar(H.view(HomeList, { &"open": show_page, &"join": join }, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.FILL })),
	], _gap(&"")), { &"gets_tighter": true }.merged({} if Ui.is_narrow() or Ui.is_flat() else { &"most": Vector2(HOME.x, 4096) }))

# Between the title and what's below it
func _gap(which: StringName) -> int:
	if _is_home(): return 16 if Ui.is_small() or Ui.is_short() else 20
	return 16 if which == &"character" else 12 if Ui.is_small() and which == &"list" else 20

func _sheet(which: StringName) -> Array:
	# The sign at the top would lie behind it
	var lost: Variant = H.text(Hud.LOST, &"Problem") if UiState.the.is_lost() else null
	var content := H.column([_heading(which) if which != &"list" else null, lost, _page(which)], _gap(which))
	if _is_home(): return [_frame(which, content, { &"most": Vector2(4096, Ui.room().y * CHARACTER_HIGH) } if which == &"character" and Ui.is_narrow() else {}, &"MenuPage" if Ui.is_small() and which != &"character" else &"MenuHome")]
	if which == &"character":
		var narrow := Ui.is_narrow()
		return [_frame(which, content, { &"edges": Ui.safe + Vector4(GAP if narrow else GAP * 2, GAP, GAP, GAP), &"most": Vector2(4096, Ui.room().y * CHARACTER_HIGH) if narrow else Vector2(minf(WIDTHS[which], Ui.size.x * 0.54), CHARACTER_TALL), &"is_tall": true })]
	const EDGE := 16.0
	const PHONE := 640.0
	var side := 8.0 if Ui.size.x < PHONE and which != &"list" else EDGE
	var width: float = WIDTHS.get(which, USUAL_WIDTH)
	if which == &"list" and Ui.is_low(): width = 576
	# All of the map is in sight
	if which == &"map": width = minf(width, Ui.room().y - 64)
	return [
		H.keyed(&"shade", H.of(ColorRect, { &"color": Color(0, 0, 0, SHADE) }, null, { &"gui_input": _close_beside })),
		H.keyed(&"sheet", H.of(UiSheet, { &"edges": Ui.safe + Vector4(side, EDGE, side, EDGE), &"most": Vector2(width, MOST_TALL if _is_tall(which) and which != &"settings" else 4096), &"is_tall": _is_tall(which), &"gets_tighter": which == &"list" }, H.panel(&"Menu" if which == &"list" else &"MenuPage", content), { &"covers": _behind.cover })),
	]

func _close_beside(event: InputEvent) -> void: if event is InputEventMouseButton and event.pressed: close()

func _heading(which: StringName) -> Dictionary:
	var title: String = TITLES.get(which, "")
	var here: String = UiState.the.about().get("name", "")
	if which == &"camp": title = here if here else "Camp"
	if which == &"camps": title = "Camps" if _is_home() else "Other camps"
	# The icons of both buttons are where what's below begins and ends
	const PAST := -6
	return H.row([
		H.room(Vector4(PAST, 0, 0, 0), H.button("", &"BackButton", back, { &"icon": &"arrow-left", &"tooltip_text": "Back", &"least": Vector2(32, 32), &"accessibility_name": "Back" }), { &"size_flags_vertical": H.MIDDLE }),
		UiSnug.of(H.label(title, &"Title", { &"size_flags_horizontal": H.FILL }), H.room(Vector4(26, 0, 0, 0), H.view(CollectionCount)) if which == &"catches" else null),
		H.room(Vector4(0, 0, PAST, 0), H.button("", &"IconButton", close, { &"icon": &"x", &"tooltip_text": "Close", &"least": Vector2(32, 32), &"accessibility_name": "Close" }), { &"size_flags_vertical": H.MIDDLE }) if not _is_home() else null,
	], 8, { &"custom_minimum_size": Vector2(0, 36) })

func _page(which: StringName) -> Variant:
	var fills := { &"size_flags_vertical": H.FILL }
	match which:
		&"list": return H.view(GameList, { &"open": show_page, &"close": close }, fills)
		&"character": return H.view(CharacterPage, { &"is_home": _is_home(), &"is_introducing": is_introducing, &"join": func() -> void: _enter(UiState.the.target) }, fills)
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
		_enter(target)
		return
	Ui.game.set_target(target)
	show_page(&"character")
	is_introducing = true
	rerender()

# At a camp, everyone is there to talk to, but not for what's already written to someone else
func _enter(target: Dictionary) -> void:
	if not Ui.root.chat.has_message(): ChatTalk.write_to_everyone()
	Ui.game.join(target)

# --- The character and the keys

func _make_room(rect: Rect2) -> void:
	if not _is_home() and page != &"character": return
	const FULL_WIDTH := 0.6
	var logo := Ui.safe.y + (64.0 if page == &"" and Ui.is_narrow() else 0.0)
	if rect.size.x < Ui.size.x * FULL_WIDTH: Ui.game.set_menu_size(rect.end.x, 0, 0)
	else: Ui.game.set_menu_size(0, Ui.size.y - rect.position.y, logo)

# Whoever has no mouse goes on from the first thing on a page, or from the entry that led to the one they were on
func _focus_soon() -> void:
	if page == &"" and not _is_home(): return
	await get_tree().process_frame
	if not is_inside_tree(): return
	# A page that begins with something to type into has seen to it itself, and whoever writes to a friend or the party goes on with that
	var has_it := get_viewport().gui_get_focus_owner()
	if has_it is LineEdit and (is_ancestor_of(has_it) or Ui.root.chat.is_ancestor_of(has_it)) and has_it.is_visible_in_tree():
		_left = &""
		return
	# Whoever was sent out with a page open didn't ask for this one either
	if _is_home() and page == &"" and UiState.the.error: is_unasked = true
	if is_unasked: return
	var from := find_button(self, _left) if _left else null
	_left = &""
	if from:
		_focus_on(from)
		UiScroll.bring_into_view(from)
	else: focus_first()

static func _focus_on(what: Control) -> void: what.grab_focus(Ui.device != &"pad")

# Nobody signs out by pressing the same button twice
func _first() -> UiButton: return null if page == &"account" and UiState.the.is_signed_in() else find_button(self)

# Where to begin on something that's open, or to go on if what they were on isn't there anymore
static func first_in(layer: Control) -> Control:
	var first: UiButton = layer._first() if layer is Menu else find_button(layer, AskingDialog.START)
	if not first and not layer is Menu: first = find_button(layer)
	if first: return first
	var all := PadInput.controls_in(layer)
	return all[0] if all else null

# The first thing there's something to do with. Without any, it's what leads out of there, until the page has been read and has more.
func focus_first() -> void:
	const LOOKS := 0.1
	const MOST := 50
	if Ui.device == &"touch": return
	var first := _first()
	var out := null if first else _find(self, func(one: UiButton) -> bool: return one.accessibility_name in WAYS_OUT)
	if first or out: _focus_on(first if first else out)
	if not out: return
	for i in MOST:
		await get_tree().create_timer(LOOKS).timeout
		if not is_instance_valid(out) or not out.has_focus(): return
		first = _first()
		if not first: continue
		_focus_on(first)
		return

# The first one there's something to do with that isn't rash, or the one with this mark
static func find_button(node: Node, mark := &"") -> UiButton:
	return _find(node, func(one: UiButton) -> bool: return one.mark == mark if mark else not one.is_rash and one.accessibility_name not in WAYS_OUT)

static func _find(node: Node, check: Callable) -> UiButton:
	if node is CanvasItem and not node.visible: return null
	if node is UiButton and not node.disabled and check.call(node): return node
	for child in node.get_children():
		var found := _find(child, check)
		if found: return found
	return null
