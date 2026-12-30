class_name SignInBox
extends UiView
# The button to sign in with. A browser goes to Discord with it. The program has one do that, and shows here how that goes. Steam's version has
# one for Steam before it, with which there's nothing more to do. No page begins on what opens the browser: see Menu.find_button.

const PROBLEMS := {
	"over": "That sign-in is over. Try again to get a new code.",
	"failed": "Signing in didn't work. Please try again.",
	"often": "Those were too many tries. Please wait a minute.",
	"no_steam": "Steam doesn't answer. Is it running and online?",
	"no_steam_here": "Signing in with Steam doesn't work right now. Discord does.",
	"too_old": "Signing in only works in the browser for now.",
}

func mounted() -> void: watch(&"signing_in", &"has_sign_in_failed", &"takes_steam")

func render() -> Variant:
	var state := UiState.the
	var how: String = state.signing_in.get("state", "failed" if state.has_sign_in_failed else "")
	if how == "waiting": return _waiting(state.signing_in)
	var has_steam := Ui.game.has_steam()
	return H.column([
		H.button("Continue with Steam", &"Primary", Ui.game.sign_in_with_steam, { &"icon": &"steam", &"least": Vector2(0, 40), &"is_off": how == "starting" }) if has_steam else null,
		H.button("Continue with Discord", &"Outline" if has_steam else &"Primary", Ui.game.sign_in, { &"icon": &"discord", &"least": Vector2(0, 40), &"is_off": how == "starting", &"is_rash": true }),
		H.text(PROBLEMS[how], &"Problem") if how in PROBLEMS else null,
		H.text("Already playing with Discord? Continue with it, and connect Steam after that.", &"Muted") if has_steam else null,
	], 16)

func _waiting(signing_in: Dictionary) -> Dictionary:
	var is_easy: bool = signing_in.get("is_easy", false)
	return H.column([
		H.text("Go on in your browser. After that, you're signed in here." if is_easy else "Go on in your browser. It asks whether this is your game, which has this code:", &"Large"),
		null if is_easy else H.panel(&"MutedBox", H.label(signing_in.code, &"Code", { &"size_flags_horizontal": H.FILL, &"horizontal_alignment": HORIZONTAL_ALIGNMENT_CENTER, &"custom_minimum_size": Vector2(0, 48), &"vertical_alignment": VERTICAL_ALIGNMENT_CENTER })),
		H.grid(2, [
			H.button("Open again", &"Primary", Ui.game.open_sign_in, { &"icon": &"external-link", &"is_rash": true, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) }),
			H.button("Cancel", &"Outline", Ui.game.cancel_sign_in, { &"icon": &"x", &"is_rash": true, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) }),
		]),
		H.text(("No browser here? Open %s on another device and type %s there." % [signing_in.address, signing_in.code]) if is_easy else
			"No browser here? Open %s on another device and type the code there." % signing_in.address, &"Muted"),
	], 16)
