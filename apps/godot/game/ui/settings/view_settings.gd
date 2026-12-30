class_name ViewSettings
# How the player likes to see the world, whatever it's like at the camp

# When there's an aurora to see
const DARK := [&"sunset", &"night"]
const WEATHERS := { clear = "Clear", cloudy = "Cloudy", rain = "Rain", storm = "Storm", fog = "Fog", snow = "Snow", blizzard = "Blizzard" }

static func season_names() -> Dictionary:
	var names := {}
	for season: String in Season.SEASONS: names[season] = SeasonWords.WORDS[season].name
	return names

# The settings have their options as StringNames
static func _named(names: Dictionary) -> Dictionary:
	var all := { &"camp": "Camp" }
	for name: String in names: all[StringName(name)] = names[name]
	return all

static func _pick_aurora(picked: StringName) -> void:
	Settings.change({ &"aurora": picked }.merged({ &"time": &"night" } if picked == &"on" and not Settings.of(&"time") in DARK else {}))

static func rows() -> Array:
	var how := " Tap the screen to bring them back." if Photo.can_tap() else " Open the menu to bring them back." if Ui.device == &"pad" else ""
	return [
		Rows.group("World", [
			SettingsPage.pick("Time", &"time", { &"camp": "Camp", &"sunrise": "Sunrise", &"noon": "Noon", &"evening": "Evening", &"sunset": "Sunset", &"night": "Night" }),
			SettingsPage.pick("Weather", &"weather", _named(WEATHERS)),
			SettingsPage.pick("Season", &"season", _named(season_names())),
			SettingsPage.pick("Northern lights", &"aurora", { &"camp": "Camp", &"on": "On", &"off": "Off" }, "On also makes it night, as they only show in the dark.", false, _pick_aurora),
		], { &"about": SettingsPage.note("Only you see what you pick here. Camp keeps it the way it is for everyone.") }),
		Rows.group("Picture", [
			SettingsPage.pick("Brightness", &"brightness", { &"dim": "Dim", &"usual": "Normal", &"bright": "Bright" }),
			SettingsPage.pick("Colors", &"colors", { &"soft": "Soft", &"usual": "Normal", &"vivid": "Vivid" }),
		]),
		Rows.group("Text and buttons", [
			SettingsPage.pick("Menu colors", &"theme", { &"system": "Automatic", &"light": "Light", &"dark": "Dark" }, "Automatic goes by your device."),
			SettingsPage.pick("Text size", &"text_size", { &"usual": "Normal", &"large": "Large", &"largest": "Very large" }, "For the chat, and for names and speech bubbles above heads."),
			SettingsPage.pick("Interface size", &"interface_size", { &"75": "75%", &"100": "100%", &"125": "125%", &"150": "150%", &"200": "200%" }, "Everything that isn't the world: menus, buttons and the chat.") if WindowMode.can_change() else null,
			SettingsPage.pick("Names above heads", &"names", { &"everyone": "Everyone", &"friends": "Friends", &"nobody": "Nobody" }, "Friends also shows everyone in your party."),
			SettingsPage.switch("Less motion", &"less_motion", "For when moving pictures make you feel sick. The camera moves calmly, lightning doesn't flicker, and menus open without animations."),
			# There's nothing to hide before
			Rows.button_row("Screenshot mode", "Hides all buttons, names and the chat." + how, H.row([
				KeyCap.key(Keys.name_for(&"photo")) if Ui.device == &"keys" and not Ui.is_coarse else null, SettingsPage.small_button(&"eye-off", "Hide all", UiState.the.change.bind({ &"is_photo": true })),
			], 12)) if not UiState.the.is_in_menu() else null,
		]),
		ResetRow.of_page(&"view", "View"),
	]
