class_name HintRow
extends UiView
# What to press, for those who don't know yet, at the bottom of the screen: three things for someone's first minutes, one after the
# other, how to throw a snowball, and how to get up again. For fingers it's right above the stick. Each goes away once it's done, or after a while, and doesn't come back for good.
# The time that one has only goes by while it can be read and followed: not while they sit, swim or fish.
# Props: is_quiet, while something else is in front of the world, and is_writing(), whether they write

# In this order, each after so many seconds without one, for whoever finds out by themselves
const FIRST: Array[StringName] = [&"walk", &"run", &"emotes"]
const BEFORE: Array[float] = [1.5, 4.0, 8.0]
# How long there's one of these, and how long the one for a snowball is there before it comes back another time, in seconds
const LASTS := 25.0
const SNOW_LASTS := 8.0
const SNOW_RESTS := 45.0
# How long someone has to sit or lie before there's the one for getting up, and how long that's there, in seconds
const UP_AFTER := 2.0
const UP_LASTS := 8.0
const TICK := 0.25
# How long they have to walk or run for it to be no accident, in seconds
const MEANT := 0.5

# The one of `FIRST` that's there, and since when, in seconds that they played
var _now := &""
var _time := 0.0
var _began := 0.0
var _ended := 0.0
var _went := { &"walk": 0.0, &"run": 0.0 }
var _snow_began := -INF
# When they were last on their feet, and until when it says how to get back up, which it does once each time
var _stood := 0.0
var _up_until := 0.0
# The one that's drawn
var _drawn := &""

func mounted() -> void:
	watch(&"snowball")
	watch_screen()
	watch_settings(&"keys", &"always_run", &"swap_sticks")

static func _rests() -> bool:
	var emote := Ui.game.current_emote()
	return emote == "sit" or Looks.is_lying(emote)

# Nobody walks, runs or bends down for snow from a log, or while they swim or go under
static func _has_to_wait() -> bool: return _rests() or not Ui.game.is_on_foot()

# Nor does the benchmark need any, where nobody plays, and which counts what's drawn
func _is_quiet() -> bool: return props.get("is_quiet", false) or HudButton.are_covered

func step(seconds: float) -> void:
	if _is_quiet() or props.is_writing.call(): return
	_time += seconds
	if _has_to_wait():
		# As if none of this time had gone by for them
		_began += seconds
		_ended += seconds
		if _time - seconds - _snow_began < SNOW_LASTS: _snow_began += seconds
	if Learned.is_new(): _follow_first(seconds)
	# It's also gone from the paw for whoever sits down or goes fishing with it
	if Ui.game.is_throwing(): Learned.master(&"throw")
	_follow_rest()
	if _wants_snow() and not _shown() and UiState.the.snowball == &"near" and not _is_busy_with_first() and not Learned.knows(&"snowball") and _time - _snow_began > SNOW_LASTS + SNOW_RESTS:
		_snow_began = _time
		Learned.note(&"snowball")
	# Some only end as time goes by
	if _shown() != _drawn or not _has_more(): rerender()

func _follow_first(seconds: float) -> void:
	var pace := Ui.game.pace()
	if pace: _went[&"walk"] += seconds
	if pace == &"run": _went[&"run"] += seconds
	for one: StringName in _went: if _went[one] >= MEANT: Learned.master(one)
	if _now and (Learned.knows(_now) or _time - _began > LASTS):
		Learned.master(_now)
		_now = &""
		_ended = _time
	if _now or _has_to_wait(): return
	for i in FIRST.size():
		if Learned.knows(FIRST[i]): continue
		if _time - _ended >= BEFORE[i]:
			_now = FIRST[i]
			_began = _time
		return

func _follow_rest() -> void:
	if not _rests():
		_stood = _time
		_up_until = 0.0
	elif not _up_until and _time - _stood > UP_AFTER and not Learned.knows(&"up"):
		_up_until = _time + UP_LASTS
		Learned.note(&"up")

# Fingers have a button for it
func _wants_snow() -> bool: return Ui.device != &"touch" and not Learned.knows(&"throw")

func _is_busy_with_first() -> bool: return Learned.is_new() and not FIRST.all(Learned.knows)

# Which one there is right now, or none
func _shown() -> StringName:
	if _is_quiet(): return &""
	if _up_until > _time: return &"up"
	# Whoever just did it knows it already, also before the next step
	if _now and not Learned.knows(_now) and not _has_to_wait(): return _now
	if not _wants_snow(): return &""
	if UiState.the.snowball == &"held": return &"throw"
	return &"snowball" if UiState.the.snowball and _time - _snow_began < SNOW_LASTS and not _has_to_wait() else &""

# What to press for it, and what it does
static func words(what: StringName) -> Array:
	var is_touch := Ui.device == &"touch"
	var is_pad := Ui.device == &"pad"
	var sticks := ["Right stick", "Left stick"] if Settings.of(&"swap_sticks") else ["Left stick", "Right stick"]
	match what:
		&"walk":
			if is_touch: return [[KeyCap.touch()], "Drag here to walk"]
			if is_pad: return [[KeyCap.key(sticks[0], &"KeyCapRound")], "Walk"]
			return [[&"forward", &"left", &"back", &"right"].map(func(way: StringName) -> Dictionary: return KeyCap.key(Keys.name_for(way), &"KeyCapRound")), "Walk"]
		&"run":
			if is_touch: return [[KeyCap.touch()], "Push all the way to run" if Settings.of(&"always_run") else "Push further to run"]
			return [[KeyCap.button(&"r2", &"KeyCapRound") if is_pad else KeyCap.key(Keys.name_for(&"run"), &"KeyCapRound")], "Run"]
		&"emotes":
			return [[H.icon(&"smile") if is_touch else KeyCap.action(&"emotes", &"l1", &"KeyCapRound")], "Wave, dance or sit"]
		&"up":
			return [[KeyCap.action(&"jump", &"south", &"KeyCapRound")], "Walk to get up" if is_touch else "Get up"]
	return [[KeyCap.key("Right" if is_pad else Keys.name_for(&"snowball"), &"KeyCapRound")], "Throw it" if what == &"throw" else "Make a snowball"]

func render() -> Variant:
	var what := _shown()
	_drawn = what
	var hint: Array = words(what) if what else []
	return [
		H.made(H.panel(&"Hint", H.row([H.row(hint[0], 2), H.label(hint[1], &"Bold")]), H.THROUGH.merged({ &"size_flags_horizontal": H.MIDDLE })), func(panel: Control) -> void: AboveWorld.hint = panel) if hint else null,
		H.keyed(&"tick", H.every(TICK, step.bind(TICK))) if _has_more() else null,
	]

# Nothing has to be looked at anymore by those who know it all
func _has_more() -> bool: return _is_busy_with_first() or not Learned.knows(&"up") or _up_until > _time or not Learned.knows(&"throw") and (UiState.the.snowball != &"" or _now != &"")
