class_name CampPage
extends UiView
# About the camp the player is at. Its owner changes it here.

var _tab := "Camp"

func mounted() -> void: watch(&"camp")

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	var camp := UiState.the.camp
	if not camp: return null
	var about: Dictionary = camp.about
	var invite: Variant = H.view(InviteRow, { &"code": about.code }) if about.code else null
	if not camp.mayChange: return UiScroll.around([invite, H.text(
		"Bring your friends along with an invite. Only the owner can change this camp, or its time and weather." if about.code
		else "The big island belongs to everyone, so nobody can change it. To decide on the time, the weather and who can come, make a camp of your own in Menu > Other camps.",
		&"Large",
	)])
	var sky := H.view(SkySettings, { &"sky": camp.sky, &"now": Ui.game.now, &"is_patient": true, &"change": Ui.game.change_sky, &"about": "This is for everyone at the camp. A sky of your own is in Settings > View." })
	# On a server without accounts, there's only the sky to change
	if not about.code: return Tabs.of([["Time and weather", sky]], "", _pick)
	return Tabs.of([
		["Camp", [invite, CampDetails.rows(CampDetails.only(about), Ui.game.change_details)]],
		["Island", H.keyed("%s %d" % [about.island, about.seed], H.view(IslandPicker, { &"island": about.island, &"seed": about.seed, &"is_new": false, &"change": func(picked: Dictionary) -> void: Ui.game.change_details(CampDetails.only(about).merged(picked, true)) }))],
		["Time and weather", sky],
		["Kept out", H.view(KeptOutList)],
	], _tab, _pick)
