class_name ConnectBox
extends UiView
# In Steam's version: connects the other one of Discord and Steam to the player's account, so that they can sign in with both

const PROBLEMS := {
	"other": "Your account is connected to another %s already.",
	"no_steam": "Steam doesn't answer. Is it running and online?",
	"failed": "Connecting didn't work. Please try again.",
	"canceled": "Nothing was connected, as you canceled at Discord.",
	"over": "That took too long. Please try again.",
	"often": "Those were too many tries. Please wait a minute.",
}
# Two accounts never become one, as something of one of them would be lost. How to go on with one, by what they wanted to connect.
const TAKEN := {
	"discord": "That Discord already has a Pawfire account. Nothing was changed. To use that one here, delete this account, continue with Discord, and connect Steam there. Your characters stay on this device.",
	"steam": "Your Steam already has a Pawfire account. Nothing was changed. To connect Steam here, sign out, continue with Steam, delete that account, and come back.",
}
# Before anything happens, whose account it's going to be, as several may play on one computer: who that is, and who plays in Steam
const WHOSE := {
	"discord": "Your Discord gets connected to the Pawfire account of %s from Steam, to sign in with both, also in a browser.",
	"steam": "%s from Steam gets connected to the Pawfire account of %s from Discord, to sign in with both.",
}
const NAMES := { "discord": "Discord", "steam": "Steam" }

func mounted() -> void: watch(&"connected", &"connecting", &"person")

# Which one their account lacks, or "" if there's nothing to connect
static func lacks() -> String:
	var connected := UiState.the.connected
	if not Ui.game.has_steam() or not connected: return ""
	for one: String in NAMES: if not connected.get(one): return one
	return ""

func render() -> Variant:
	var to := lacks()
	if not to: return null
	var connecting := UiState.the.connecting
	var how: String = connecting.get("state", "") if connecting.get("to") == to else ""
	if how == "waiting":
		return H.column([
			H.text("Go on in your browser. The Discord you pick there gets connected to the Pawfire account of %s." % Ui.game.steam_name(), &"Large"),
			H.grid(2, [
				H.button("Open again", &"Primary", Ui.game.open_connect, { &"icon": &"external-link", &"is_rash": true, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) }),
				H.button("Cancel", &"Outline", Ui.game.cancel_connect, { &"icon": &"x", &"is_rash": true, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) }),
			]),
		], 16)
	var problem: String = TAKEN[to] if how == "taken" else PROBLEMS.get(how, "")
	if "%s" in problem: problem = problem % NAMES[to]
	var more := { &"icon": StringName(to), &"least": Vector2(0, 40), &"is_off": how == "starting", &"is_rash": true }
	var player := Ui.game.steam_name()
	return H.column([
		H.text(WHOSE[to] % (player if to == "discord" else [player, AccountPage.name_of()]), &"Muted"),
		H.button("Connect " + NAMES[to], &"Outline", Ui.game.connect_discord if to == "discord" else Ui.game.connect_steam, more),
		H.text(problem, &"Problem") if problem else null,
	], 12)
