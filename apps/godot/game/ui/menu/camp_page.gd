class_name CampPage
extends UiView
# About the camp the player is at. Its owner changes it here, and camp moderators some of it. At everyone's camp, developers do.

# How long the server has to take what they changed, in seconds. It doesn't want it after that.
const ANSWERED := 5.0

var _tab := "Camp"
# What they changed that the server hasn't told about yet. Once it's known, others may change it too.
var _changed := {}
# All that each of it was changed to and that the server hasn't told about yet, the first one first
var _sent := {}
# When each of it was changed, counted up
var _since := {}
var _times := 0
var _known := {}
# The code of the camp that this is about
var _where: Variant

func mounted() -> void:
	watch(&"camp", &"players", &"bad_name")
	watch_screen()

func seen() -> void: UiState.the.change({ &"bad_name": "" })

func _about() -> Dictionary:
	var about := UiState.the.about()
	if about.get("code") != _where:
		_changed = {}
		_sent = {}
		_known = about
	_where = about.get("code")
	# Something that's changed back and forth stays the last of it, until the server has told about that one as well
	for name: String in _changed.keys(): if about.get(name) != _known.get(name):
		# Not with find, for which the 4 that was sent isn't the 4.0 that comes back
		_sent[name] = _sent[name].slice(_sent[name].find_custom(func(one: Variant) -> bool: return one == about.get(name)) + 1)
		if not _sent[name]: _changed.erase(name)
	_known = about
	return about.merged(_changed, true)

func _change(part: Dictionary) -> void:
	var about := _about()
	if not about: return
	for name: String in part: _sent[name] = _sent[name] + [part[name]] if name in _changed else [part[name]]
	_changed = _changed.merged(part, true)
	Ui.game.change_details(Camps.with_change(CampDetails.only(about), part))
	_times += 1
	var now := _times
	for name: String in part: _since[name] = now
	rerender()
	if not is_inside_tree(): return
	await get_tree().create_timer(ANSWERED).timeout
	for name: String in part: if _since[name] == now: _changed.erase(name)
	rerender()

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	var camp := UiState.the.camp
	if not camp: return null
	var about: Dictionary = _about()
	var state := UiState.the
	var rank := state.camp_rank()
	var is_owner := rank == CampTeam.OWNER
	var invite: Variant = H.view(InviteRow, { &"code": about.code, &"own": about.name if is_owner else "" }) if about.code else null
	if not camp.mayChange and not rank: return UiScroll.around([invite, H.text(
		"Bring your friends along with an invite. Only the owner and the camp moderators can change this camp, or its time and weather." if about.code
		else "The big island belongs to everyone, so nobody can change it. To decide on the time, the weather and who can come, make a camp of your own in Menu > Other camps.",
		&"Large",
	)])
	var sky := H.view(SkySettings, { &"sky": camp.sky, &"now": Ui.game.now, &"is_patient": true, &"change": Ui.game.change_sky, &"about": "This is for everyone at the camp. A sky of your own is in Settings > View." })
	# On a server without accounts, there's only the sky to change
	if not about.code: return Tabs.of([
		["Camp", CampDetails.rows(CampDetails.only(about), _change, true, true)],
		["Time and weather", sky],
	] if state.my_role() == "developer" else [["Time and weather", sky]], _tab, _pick)
	var address := state.camp_address()
	# Older servers have neither camp moderators nor a history
	var is_new: bool = state.players.get(state.you, {}).get("isCampModerator") != null
	return Tabs.of([
		["Camp", [invite, CampDetails.rows(CampDetails.only(about), _change, is_owner)]],
		["Island", H.keyed("%s %d" % [about.island, about.seed], H.view(IslandPicker, { &"island": about.island, &"seed": about.seed, &"is_new": false, &"change": _change }))] if is_owner else null,
		["Time and weather", sky],
		["People", [H.view(CampModerators, { &"camp": address, &"name": about.name, &"is_here": true }) if is_new else null, H.view(KeptOutList, { &"camp": address })], 24],
		["History", H.view(CampHistory, { &"camp": address })] if is_new else null,
	].filter(func(one: Variant) -> bool: return one != null), _tab, _pick)
