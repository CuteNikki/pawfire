class_name OfferButton
extends Above
# What there is to do right here, shown where it is. Props: open(wheel)

const LABELS := {
	&"takeFloatie": "Take a floatie", &"returnFloatie": "Hang it back up", &"cast": "Fish here", &"reel": "Reel in", &"hooked": "Reel in!", &"letGo": "Let it go",
	&"throwBack": "Throw it back", &"kindle": "Light the fire", &"cook": "Cook something", &"cookCatch": "Cook it", &"takeOff": "Take it off", &"takeOffDone": "Just right!",
	&"takeOffBurning": "It burns!", &"eat": "Eat it", &"sit": "Sit",
}

func mounted() -> void:
	super()
	watch(&"offer", &"players")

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
	if not offer: return null
	return pill(KeyCap.action(&"offer", &"west", &"KeyCapRound"), _play(offer.get("seat", {})) if offer.kind == &"play" else LABELS[StringName(offer.kind)], func() -> void:
		if wheel(): props.open.call(wheel())
		else: Ui.game.take_offer())
