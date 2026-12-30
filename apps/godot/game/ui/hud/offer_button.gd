class_name OfferButton
extends Above
# What there is to do right here, shown where it is. Props: open(wheel)

const LABELS := {
	&"takeFloatie": "Take a floatie", &"returnFloatie": "Hang it back up", &"cast": "Fish here", &"reel": "Wait for a bite", &"hooked": "Reel in!", &"letGo": "Let it go",
	&"throwBack": "Throw it back", &"kindle": "Light the fire", &"cook": "Cook something", &"cookCatch": "Cook it", &"takeOff": "Take it off", &"takeOffDone": "Just right!",
	&"takeOffBurning": "It burns!", &"eat": "Eat it", &"sit": "Sit",
}

# What there is to do in so many places, or for so long, that it would be on the screen for good. Those who have done it a few
# times only see it for a moment, in seconds: the key still does it. Fingers have nothing but this to tap.
const EVERYWHERE: Array[StringName] = [&"cast", &"letGo", &"throwBack"]
const MOMENT := 4.0
# What does the same thing as another one: nobody has to wait for these after it, see `KeyTurns`
const SAME := { &"hooked": &"reel", &"takeOffDone": &"takeOff", &"takeOffBurning": &"takeOff" }

var _seen := &""
var _is_over := false
var _moment := Timer.new()

func mounted() -> void:
	super()
	watch(&"offer", &"players")
	# Nothing is made anew while it's out of sight, so it can't be noticed there
	_follow(UiState.the.changed, func(name: StringName) -> void: if name == &"offer": _follow_offer(UiState.the.offer.get("kind", &"")))
	_moment.one_shot = true
	_moment.timeout.connect(func() -> void:
		_is_over = true
		rerender())
	add_child(_moment, false, INTERNAL_MODE_BACK)

# What the key does right now, or ""
static func asks() -> String:
	var kind: StringName = UiState.the.offer.get("kind", &"")
	return SAME.get(kind, kind)

# Does it, or opens the wheel for it with `open`
static func take(open: Callable) -> void:
	if not KeyTurns.offer.counts(): return
	if wheel():
		open.call()
		return
	var kind: StringName = UiState.the.offer.get("kind", &"")
	if kind in EVERYWHERE: Learned.note(kind)
	Ui.game.take_offer()

func _is_brief(kind: StringName) -> bool: return kind in EVERYWHERE and Ui.device != &"touch" and Learned.knows(kind)

func _follow_offer(kind: StringName) -> void:
	if kind == _seen: return
	_seen = kind
	_is_over = false
	if _is_brief(kind) and _moment.is_inside_tree(): _moment.start(MOMENT)
	else: _moment.stop()

# Which wheel there is for it, if it's not only one thing to do
static func wheel() -> StringName:
	var offer := UiState.the.offer
	if offer.get("kind") == &"cook": return &"cook"
	return &"games" if offer.get("kind") == &"play" and not offer.get("seat", {}).get("other") else &""

# Which game it is, and who's waiting there. Nobody yet means that any of them can be played.
static func _play(seat: Dictionary) -> String:
	if not seat.get("other"): return "Play a game"
	var name: String = UiState.the.players.get(seat.other, {}).get("name", "")
	return "Play " + BoardGames.GAME_NAMES[seat.game].to_lower() + (" with " + name if name else "")

func render() -> Variant:
	var offer := UiState.the.offer
	if not offer or (_is_over and _is_brief(offer.kind)): return null
	# Without the key for as long as it's too early for it
	return pill(null if offer.kind == &"reel" else KeyCap.action(&"offer", &"west", &"KeyCapRound"), _play(offer.get("seat", {})) if offer.kind == &"play" else LABELS[StringName(offer.kind)], take.bind(func() -> void: props.open.call(wheel())))
