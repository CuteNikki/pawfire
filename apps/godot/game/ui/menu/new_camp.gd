class_name NewCamp
extends UiView
# Everything about a camp is decided before it's made, and can be changed there later. Props: join(target)

var _tab := "Camp"
var _details := {}
# Shown as it will be, and made by the server from the same changes
var _sky := {}
var _changes := []
var _is_busy := false
var _has_failed := false

func _init() -> void:
	const OF := "'s camp"
	var most := Camps.MAX_CAMP_NAME_LENGTH - OF.length()
	var called := UiState.the.called()
	var mine := Texts.clean_text(called, most)
	# Rather the first of two names than half of the second one
	if mine != called and mine.contains(" ") and called[mine.length()] != " ": mine = mine.left(mine.rfind(" "))
	# They may not have picked a name yet
	var name := mine + OF if mine else "My camp"
	_details = { name = name, isPublic = false, accountsOnly = false, voice = true, size = Camps.USUAL_PLAYERS, tags = [], island = "medium", seed = Camps.new_seed() }
	_sky = CampSky.open_sky(_now(), CampTime.calendar())

static func _now() -> float: return Time.get_ticks_msec()

func mounted() -> void:
	watch(&"error", &"is_moving", &"phase", &"bad_name")
	watch_screen()

func seen() -> void: UiState.the.change({ &"bad_name": "" })

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func _change(details: Dictionary) -> void:
	_details = _details.merged(details, true)
	if details.has("name"): UiState.the.change({ &"bad_name": "" })
	rerender()

func _change_sky(event: Dictionary) -> void:
	_sky = CampSky.change_sky(_sky, event, _now(), CampTime.calendar())
	_changes.append(event)
	rerender()

func _create() -> void:
	# What was just typed into its name counts as well
	var typing := get_viewport().gui_get_focus_owner()
	if typing is SettledField: typing.release_focus()
	_is_busy = true
	_has_failed = false
	rerender()
	var camp := await Ui.game.make_camp(_details, _changes)
	_is_busy = false
	# That says more
	_has_failed = camp.is_empty() and not UiState.the.bad_name
	rerender()
	if camp: props.join.call(CampList.target_of(camp))

func render() -> Variant:
	if UiState.the.is_guest(): return OwnCamp.sign_in()
	var problem := UiState.the.unless_lost(OwnCamp.PROBLEM if _has_failed else UiState.the.error)
	return H.column([
		Tabs.of([
			["Camp", CampDetails.rows(_details, _change)],
			["Island", H.view(IslandPicker, { &"island": _details.island, &"seed": _details.seed, &"is_new": true, &"change": _change })],
			["Time and weather", H.view(SkySettings, { &"sky": _sky, &"now": _now, &"is_patient": false, &"change": _change_sky, &"about": "How it is when you open the camp. You can change it there at any time." })],
		], _tab, _pick),
		H.text(problem, &"Problem") if problem else null,
		H.button("Joining..." if _is_busy or UiState.the.phase == &"joining" else "Make camp and join", &"Primary", _create, { &"icon": &"tent", &"least": Vector2(0, 40), &"is_off": _is_busy or UiState.the.is_busy() }),
	], 16)
