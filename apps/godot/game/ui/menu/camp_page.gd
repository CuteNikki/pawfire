class_name CampPage
extends UiView
# About the camp the player is at. Its owner changes it here, and camp moderators some of it. At everyone's camp, developers do.

var _tab := "Camp"

func mounted() -> void: watch(&"camp", &"players")

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	var camp := UiState.the.camp
	if not camp: return null
	var about: Dictionary = camp.about
	var invite: Variant = H.view(InviteRow, { &"code": about.code }) if about.code else null
	var state := UiState.the
	var rank := state.camp_rank()
	var is_owner := rank == CampTeam.OWNER
	if not camp.mayChange and not rank: return UiScroll.around([invite, H.text(
		"Bring your friends along with an invite. Only the owner and the camp moderators can change this camp, or its time and weather." if about.code
		else "The big island belongs to everyone, so nobody can change it. To decide on the time, the weather and who can come, make a camp of your own in Menu > Other camps.",
		&"Large",
	)])
	var sky := H.view(SkySettings, { &"sky": camp.sky, &"now": Ui.game.now, &"is_patient": true, &"change": Ui.game.change_sky, &"about": "This is for everyone at the camp. A sky of your own is in Settings > View." })
	# On a server without accounts, there's only the sky to change
	if not about.code: return Tabs.of([
		["Camp", CampDetails.rows(CampDetails.only(about), Ui.game.change_details, true, true)],
		["Time and weather", sky],
	] if state.my_role() == "developer" else [["Time and weather", sky]], _tab, _pick)
	var address := state.camp_address()
	# Older servers have neither camp moderators nor a history
	var is_new: bool = state.players.get(state.you, {}).get("isCampModerator") != null
	return Tabs.of([
		["Camp", [invite, CampDetails.rows(CampDetails.only(about), Ui.game.change_details, is_owner)]],
		["Island", H.keyed("%s %d" % [about.island, about.seed], H.view(IslandPicker, { &"island": about.island, &"seed": about.seed, &"is_new": false, &"change": func(picked: Dictionary) -> void: Ui.game.change_details(Camps.with_change(CampDetails.only(about), picked)) }))] if is_owner else null,
		["Time and weather", sky],
		["People", [H.view(CampModerators, { &"camp": address, &"name": about.name, &"is_here": true }) if is_new else null, H.view(KeptOutList, { &"camp": address })], 24],
		["History", H.view(CampHistory, { &"camp": address })] if is_new else null,
	].filter(func(one: Variant) -> bool: return one != null), _tab, _pick)
