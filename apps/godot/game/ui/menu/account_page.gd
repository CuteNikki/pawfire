class_name AccountPage
extends UiView
# Signing in and out

const FAILED := "That didn't work. Check your connection and try again."
const BANNED := "That's not possible while a ban is on."
# What's asked once more before it's done
const DELETE := "delete"
const DISCONNECT := {
	"discord": "Disconnect Discord? You can only sign in with Steam then, so not in the browser version anymore. Everything saved stays in your account, and you stay signed in.",
	"steam": "Disconnect Steam? You can only sign in with Discord then. Everything saved stays in your account, and you stay signed in.",
}

# How long the answer to that is left out, in ms, as it may be where the button before was, for those who click twice
const TWICE := 400

# DELETE or one of DISCONNECT, while that's asked, and since when
var _asks := ""
var _asked_at := 0
var _is_busy := false
var _problem := ""

func mounted() -> void: watch(&"account", &"person", &"connected", &"takes_steam")

static func delete_question() -> String:
	return "Delete your account? Your camp and your friends are gone then. Your characters and catches stay %s, but are gone from all other devices." % ("in this browser" if OS.has_feature("web") else "on this device")

func _run(action: Callable) -> void:
	if _asks and Time.get_ticks_msec() - _asked_at < TWICE: return
	_is_busy = true
	_problem = ""
	rerender()
	# Whether it worked, or how disconnecting went
	var how: Variant = await action.call()
	_is_busy = false
	_problem = BANNED if how is String and how == "banned" else "" if how else FAILED
	if not _problem: _asks = ""
	rerender()

func _ask(what: String) -> void:
	_asks = what
	_asked_at = Time.get_ticks_msec()
	_problem = ""
	rerender()

# What signing in means, wherever there's a website that says so
static func terms() -> Variant:
	var website := Ui.game.website()
	if not website: return null
	return H.of(RichTextLabel, {
		&"bbcode_enabled": true, &"fit_content": true, &"theme_type_variation": &"MutedText",
		&"text": "By signing in, you agree to our [url=%s/terms]terms[/url] and [url=%s/privacy]privacy policy[/url]. Voice chat is recorded for reports." % [website, website],
	}, null, { &"meta_clicked": func(address: Variant) -> void: WebPage.open(str(address)) })

# What they can sign in with
static func ways() -> String:
	var connected := UiState.the.connected
	if not connected.get("steam"): return "Discord"
	return "Discord and Steam" if connected.get("discord") else "Steam"

static func has_both() -> bool: return UiState.the.takes_steam and ways() == "Discord and Steam"

# Whose picture and name it is comes from Discord. Someone who has only connected Steam is called what they are there.
static func name_of() -> String: return UiState.the.person.get("name", "") if UiState.the.person or ways() == "Discord" else Ui.game.steam_name()

# For what only works with an account
static func sign_in_first(why: String) -> Dictionary: return H.column([H.text(why, &"Large"), H.view(SignInBox), terms()], 16)

func render() -> Variant:
	var problem: Variant = H.text(_problem, &"Problem") if _problem else null
	if not UiState.the.is_signed_in():
		return H.column([
			H.text("Sign in to save your characters and catches, and to have them on all your devices.", &"Large"),
			H.view(SignInBox),
			H.text(("Of your Steam account, only the ID is saved. " if Ui.game.has_steam() else "") + "Of your Discord account, only the ID, name and picture are saved. Pawfire can't see your email address, your messages or your servers.", &"Muted"),
			terms(),
		], 16)
	var button := func(icon: StringName, words: String, kind: StringName, does: Callable) -> Dictionary: return H.button(words, kind, does, { &"icon": icon, &"is_off": _is_busy, &"size_flags_horizontal": H.FILL, &"least": Vector2(0, 40) })
	if _asks:
		var is_all := _asks == DELETE
		var does: Callable = Ui.game.delete_account if is_all else Ui.game.disconnect_from.bind(_asks)
		return H.column([
			H.text(delete_question() if is_all else DISCONNECT[_asks], &"Large"),
			H.grid(2, [button.call(&"trash-2" if is_all else &"unlink", "Delete" if is_all else "Disconnect", &"Danger", _run.bind(does)), button.call(&"x", "Cancel", &"Outline", _ask.bind(""))]),
			problem,
		], 16)
	var name := name_of()
	return H.column([
		H.row([
			H.of(PersonPicture, { &"side": 44 }),
			H.column([H.label(name, &"BoldLarge", { &"size_flags_horizontal": H.FILL }) if name else null, H.label("Signed in with " + ways(), &"Muted" if name else &"Large")], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
		], 12),
		H.text("Your name, characters and catches are saved, and come with you to all your devices.", &"Large"),
		H.view(ConnectBox) if ConnectBox.lacks() else null,
		# Never the only one that they can sign in with
		H.column([button.call(&"unlink", "Disconnect Discord", &"Outline", _ask.bind("discord")), button.call(&"unlink", "Disconnect Steam", &"Outline", _ask.bind("steam"))], 8) if has_both() else null,
		H.grid(2, [button.call(&"log-out", "Sign out", &"Outline", _run.bind(Ui.game.sign_out)), button.call(&"trash-2", "Delete account", &"Danger", _ask.bind(DELETE))]),
		problem,
	], 16)
