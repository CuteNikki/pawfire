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
# How often it was asked for, as an older answer may come later, also one about somebody else's
var _asked := 0

func mounted() -> void:
	watch(&"is_moving", &"phase", &"account", &"bad_name")
	watch_screen()
	_follow(UiState.the.changed, func(name: StringName) -> void:
		if name == &"camps": _follow_code()
		if name != &"account": return
		# Somebody else's
		_own = {}
		_line = []
		_has_none = false
		_has_failed = false
		_read())
	_read()

func seen() -> void: UiState.the.change({ &"bad_name": "" })

func _now() -> float: return CampTime.calendar() + _ahead

func _read() -> void:
	_asked += 1
	var mine := _asked
	var answer: Variant = await Ui.game.read_own_camp()
	if mine != _asked: return
	_has_none = answer == null
	if answer is Dictionary:
		_own = answer
		_ahead = answer.now - CampTime.calendar()
	elif answer != null: _has_failed = true
	rerender()

# Its code may be another one by now, from here or from another device
func _follow_code() -> void:
	var mine: Variant = UiState.the.camps.get("mine")
	if not mine or not _own or mine.code == _own.camp.code: return
	_own = _own.merged({ camp = _own.camp.merged({ code = mine.code }, true) }, true)
	rerender()

func _send(details: Dictionary, events: Array) -> void:
	var line := _line
	line.append([details, events])
	rerender()
	if line.size() > 1: return
	while line:
		var has_failed: bool = not await Ui.game.change_own_camp(line[0][0], line[0][1])
		# What was waiting was for a camp of somebody who isn't here anymore
		if not is_same(line, _line): return
		# With a name that isn't allowed, there's nothing wrong with the connection
		_has_failed = has_failed and not UiState.the.bad_name
		line.pop_front()
		if has_failed: await _read()
	rerender()

func _change(part: Dictionary) -> void:
	_own = _own.merged({ camp = _own.camp.merged(part, true) }, true)
	_send(Camps.with_change(CampDetails.only(_own.camp), part), [])

func _change_sky(event: Dictionary) -> void:
	_own = _own.merged({ sky = CampSky.change_sky(_own.sky, event, _now(), CampTime.calendar()) }, true)
	_send({}, [event])

func _pick(tab: String) -> void:
	_tab = tab
	rerender()

func render() -> Variant:
	if UiState.the.is_guest(): return sign_in()
	if _has_none: return H.view(NewCamp, { &"join": props.join })
	var problem: Variant = H.text(PROBLEM, &"Problem") if _has_failed and not UiState.the.is_lost() else null
	if not _own: return problem if problem else H.panel(&"MutedBox", null)
	var camp: Dictionary = _own.camp
	# Older servers know neither camp moderators nor histories
	var has_team: bool = _own.get("hasTeam", false)
	return [H.column([
		Tabs.of([
			["Camp", [H.view(InviteRow, { &"code": camp.code, &"own": camp.name }) if camp.code else null, CampDetails.rows(CampDetails.only(camp), _change)]],
			["Island", H.keyed("%s %d" % [camp.island, camp.seed], H.view(IslandPicker, { &"island": camp.island, &"seed": camp.seed, &"is_new": false, &"change": _change }))],
			["Time and weather", H.view(SkySettings, { &"sky": _own.sky, &"now": _now, &"is_patient": true, &"change": _change_sky, &"about": "This is for everyone at the camp, right away." })],
			["People", [H.view(CampModerators, { &"camp": CampTeamCalls.OWN, &"name": camp.name, &"is_here": false }) if has_team else null, H.view(KeptOutList, { &"camp": CampTeamCalls.OWN })], 24],
		] + ([["History", H.view(CampHistory, { &"camp": CampTeamCalls.OWN })]] if has_team else []), _tab, _pick),
		problem,
		H.button("Join " + camp.name, &"Primary", func() -> void: props.join.call(CampList.target_of(camp)), { &"icon": &"log-in", &"least": Vector2(0, 40), &"size_flags_horizontal": H.FILL, &"is_off": UiState.the.is_busy() }),
	], 16), H.every(MenuLists.REFRESH, Ui.game.read_camps)]
