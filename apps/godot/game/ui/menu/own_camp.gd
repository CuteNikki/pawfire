class_name OwnCamp
extends UiView
# The player's own camp, to change it or go there, or to make one. Props: join(target)

const PROBLEM := "That didn't work. Check your connection and try again."

# What guests see instead of any of it
static func sign_in() -> Dictionary: return UiScroll.around(AccountPage.sign_in_first("Sign in to make a camp of your own, which stays as you leave it."))

var _tab := "Camp"
# { camp, sky, now, hasTeam }, or empty until that's known
var _own := {}
var _has_none := false
var _has_failed := false
# What to add to this computer's clock for the server's, in ms
var _ahead := 0.0
# One change after the other, in the order they were made: [details or null, events]
var _line: Array[Array] = []

func mounted() -> void:
	watch(&"is_moving", &"phase", &"account")
	_follow(UiState.the.changed, func(name: StringName) -> void:
		if name != &"account": return
		# Somebody else's
		_own = {}
		_has_none = false
		_read())
	_read()

func _now() -> float: return CampTime.calendar() + _ahead

func _read() -> void:
	var answer: Variant = await Ui.game.read_own_camp()
	_has_none = answer == null
	if answer is Dictionary:
		_own = answer
		_ahead = answer.now - CampTime.calendar()
	elif answer != null: _has_failed = true
	rerender()

func _send(details: Dictionary, events: Array) -> void:
	_line.append([details, events])
	rerender()
	if _line.size() > 1: return
	while _line:
		_has_failed = not await Ui.game.change_own_camp(_line[0][0], _line[0][1])
		_line.pop_front()
		if _has_failed: await _read()
	rerender()

func _change(details: Dictionary) -> void:
	_own = _own.merged({ camp = _own.camp.merged(details, true) }, true)
	_send(details, [])

func _change_sky(event: Dictionary) -> void:
	_own = _own.merged({ sky = CampSky.change_sky(_own.sky, event, _now(), CampTime.calendar()) }, true)
	_send({}, [event])

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	if UiState.the.is_guest(): return sign_in()
	if _has_none: return H.view(NewCamp, { &"join": props.join })
	var problem: Variant = H.text(PROBLEM, &"Problem") if _has_failed else null
	if not _own: return problem if problem else H.panel(&"MutedBox", null)
	var camp: Dictionary = _own.camp
	# Older servers know neither camp moderators nor histories
	var has_team: bool = _own.get("hasTeam", false)
	return H.column([
		Tabs.of([
			["Camp", [H.view(InviteRow, { &"code": camp.code }) if camp.code else null, CampDetails.rows(CampDetails.only(camp), _change)]],
			["Island", H.keyed("%s %d" % [camp.island, camp.seed], H.view(IslandPicker, { &"island": camp.island, &"seed": camp.seed, &"is_new": false, &"change": func(picked: Dictionary) -> void: _change(CampDetails.only(_own.camp).merged(picked, true)) }))],
			["Time and weather", H.view(SkySettings, { &"sky": _own.sky, &"now": _now, &"is_patient": true, &"change": _change_sky, &"about": "This is for everyone at the camp, right away." })],
			["People", [H.view(CampModerators, { &"camp": CampTeamCalls.OWN, &"name": camp.name, &"is_here": false }) if has_team else null, H.view(KeptOutList, { &"camp": CampTeamCalls.OWN })], 24],
		] + ([["History", H.view(CampHistory, { &"camp": CampTeamCalls.OWN })]] if has_team else []), _tab, _pick),
		problem,
		H.button("Join " + camp.name, &"Primary", func() -> void: props.join.call(CampList.target_of(camp)), { &"least": Vector2(0, 40), &"size_flags_horizontal": H.FILL, &"is_off": UiState.the.is_busy() }),
	], 16)
