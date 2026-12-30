class_name AudioSettings
# How loud everything is, and whether and how the player talks with others

const PERCENT := { "least": 0, "most": 100, "step": 5 }
# Those with sounds that can be turned off one by one
const NATURE := { &"wind": "Wind", &"waves": "Waves", &"river": "River", &"rain": "Rain", &"thunder": "Thunder", &"birds": "Birds", &"insects": "Insects" }
const WORLD := { &"steps": "Steps", &"bell": "Collar bells", &"plants": "Plants", &"water": "Splashing", &"fishing": "Fishing", &"fire": "Fire", &"fireworks": "Fireworks", &"hugs": "Cuddles", &"eating": "Eating" }

const NO_VOICES := "This version has no voice chat yet. You can hear and talk to others when you play in your browser."

static func _volume(label: String, name: StringName, more := {}) -> Dictionary: return SettingsPage.slide(label, name, PERCENT, "%", "", more)

# Turns sounds on and off, one kind at a time
static func _kinds(names: Dictionary) -> Dictionary:
	var silenced: Array = Settings.of(&"silenced")
	return H.grid(2, names.keys().map(func(kind: StringName) -> Dictionary:
		var is_on := not kind in silenced
		var turn := func() -> void: Settings.change({ &"silenced": silenced + [kind] if is_on else silenced.filter(func(one: StringName) -> bool: return one != kind) })
		return H.button("", &"KindOn" if is_on else &"Kind", turn, { &"least": Vector2(0, 32), &"size_flags_horizontal": H.FILL, &"accessibility_name": names[kind] }, H.row([
			H.icon(&"volume-2" if is_on else &"volume-x", 16, &"primary" if is_on else &"muted-foreground"),
			H.label(names[kind], &"SmallInk" if is_on else &"SmallBold", { &"size_flags_horizontal": H.FILL }),
		]))
	), 6)

static func rows() -> Array:
	var is_guest := UiState.the.is_guest()
	var is_off: bool = not Settings.of(&"voice")
	var is_silent := is_guest or is_off
	var how := func(action: StringName) -> String:
		if Ui.device == &"touch": return "Push to talk keeps your microphone off until you tap its button."
		var its := "the %s key" % Keys.name_for(action) if Ui.device == &"keys" else Pad.name_of(PadInput.ACTIONS.find_key(action)) + " on your controller"
		return "Push to talk only turns your microphone on while you hold %s." % its
	var talks := { &"push": "Push to talk", &"open": "Always on" }
	return [
		Rows.group("Volume", [
			_volume("Overall", &"main_volume"),
			SettingsPage.slide("Music", &"music_volume", PERCENT, "%", "On the home screen, and now and then at a camp."),
			_volume("Nature", &"nature_volume", { &"below": _kinds(NATURE) }),
			_volume("Steps and actions", &"world_volume", { &"below": _kinds(WORLD) }),
			_volume("Chat and notifications", &"message_volume"),
			_volume("Menus and buttons", &"menu_volume"),
			H.view(SpeakerSettings) if WindowMode.can_change() else null,
			SettingsPage.pick("In the background", &"background", { &"all": "Everything", &"messages": "Messages", &"nothing": "Nothing" }, "What you hear from another tab or app. Messages includes voice chat."),
		]),
		Rows.group("Voice chat", [Rows.inset(H.text(NO_VOICES, &"Muted"))]) if not Ui.game.has_voices() else Rows.group("Voice chat", [
			SettingsPage.switch("Hear and talk to others", &"voice", "With players nearby, and with your party wherever they are." + (" Guests can only listen. Sign in from the menu to talk." if is_guest else "")),
			SettingsPage.slide("How far you hear others", &"hears_until", Settings.VOICE_DISTANCE, " m", "Voices get quieter until then.", { &"is_off": is_off }),
			SettingsPage.slide("How far others hear you", &"heard_until", Settings.VOICE_DISTANCE, " m", "Nobody further away gets your voice, however far they hear.", { &"is_off": is_silent }),
			_volume("Volume of players nearby", &"voice_volume", { &"is_off": is_off }),
			_volume("Volume of your party", &"party_volume", { &"is_off": is_off }),
			SettingsPage.pick("Talking to players nearby", &"microphone", talks, how.call(&"talk"), is_silent),
			SettingsPage.pick("Talking to your party", &"party_microphone", talks, how.call(&"party"), is_silent),
			H.view(MicrophoneSettings, { &"is_off": is_silent }),
			SettingsPage.switch("Noise suppression", &"noise_suppression", "Takes out noise around you, such as fans and keyboards, but can make your voice sound worse.", is_silent),
			SettingsPage.switch("Echo cancellation", &"echo_cancellation", "Keeps others from hearing themselves through your speakers, but can cut out your voice. You don't need it with headphones.", is_silent),
		]),
		ResetRow.of_page(&"audio", "Audio"),
	]
