extends RefCounted
# The connection to the Steam that has started the game, through GodotSteam: tools/steam/library.sh. Only Steam's version has that, and
# this folder. Without Steam, all of this does nothing, and the game goes on as it would anywhere else.

# A friend's "Join game" was pressed while the game is open: what's in there is what their own game has told Steam for that
signal asked_to_join(link: String)
# Steam was closed, which ends all of this
signal ended
# The keyboard on the screen
signal closed_keyboard

const LIBRARY := "res://tools/steam/godotsteam.gdextension"
const CLASS := &"Steam"
# Which app it is there, as in the scripts that bring it there. If Steam has started the game, it says so itself.
const APP := "res://tools/steam/app.json"
const STARTED_AS := "SteamAppId"
# What Steam's functions call it when something worked, the first for the start and the second for everything else
const STARTED := 0
const WORKED := 1
# Whom tickets are for, as the server says it when it asks Steam about one: apps/server/src/accounts/steam.ts
const IDENTITY := "pawfire"
# How long Steam may take for one, in ms
const PATIENCE := 10_000
# What Steam Deck says about itself
const DECK := "SteamDeck"
const ONE_LINE := 0
const NUMBERS := 3

# GodotSteam's own, or one that acts like it in a test. Null without Steam.
var steam: Object
# What came for the tickets that someone waits for, by their numbers
var _tickets: Dictionary[int, String] = {}

func is_open() -> bool: return steam != null

func open(given: Object = null) -> void:
	steam = given if given else _load()
	if not steam: return
	var started: Dictionary = steam.steamInitEx(0 if OS.has_environment(STARTED_AS) else _app(), false)
	if started.get("status") != STARTED:
		print("Without Steam: ", started.get("verbal"))
		steam = null
		return
	steam.join_game_requested.connect(func(_friend: int, link: String) -> void: asked_to_join.emit(link))
	steam.new_launch_url_parameters.connect(func() -> void: asked_to_join.emit(launched_with()))
	steam.get_ticket_for_web_api.connect(_hear_ticket)
	steam.floating_gamepad_text_input_dismissed.connect(closed_keyboard.emit)
	steam.steam_shutdown.connect(func() -> void:
		steam = null
		ended.emit())

func close() -> void:
	if steam: steam.steamShutdown()
	steam = null

# What Steam has to say comes here, so once a frame
func step() -> void: if steam: steam.run_callbacks()

static func _load() -> Object:
	if not ClassDB.class_exists(CLASS) and FileAccess.file_exists(LIBRARY): GDExtensionManager.load_extension(LIBRARY)
	return Engine.get_singleton(CLASS) if Engine.has_singleton(CLASS) else null

static func _app() -> int:
	var about: Variant = JSON.parse_string(FileAccess.get_file_as_string(APP))
	return int(about.app)

# Who plays, or "" without Steam
func player() -> String: return str(steam.getSteamID()) if steam else ""

# What they are called there
func name_of_player() -> String: return steam.getPersonaName() if steam else ""

# What the game was started with, when Steam keeps that from the command line: a setting there
func launched_with() -> String: return steam.getLaunchCommandLine() if steam else ""

# Proves to the server who plays: { number, words }, or empty if Steam gives out none. It's over with `cancel_ticket`.
func ticket() -> Dictionary:
	if not steam: return {}
	var number: int = steam.getAuthTicketForWebApi(IDENTITY)
	if not number: return {}
	var until := Time.get_ticks_msec() + PATIENCE
	while steam and number not in _tickets and Time.get_ticks_msec() < until: await Engine.get_main_loop().process_frame
	var words: String = _tickets.get(number, "")
	_tickets.erase(number)
	if words: return { number = number, words = words }
	cancel_ticket(number)
	return {}

func cancel_ticket(number: int) -> void: if steam: steam.cancelAuthTicket(number)

func _hear_ticket(number: int, result: int, size: int, buffer: PackedByteArray) -> void:
	_tickets[number] = buffer.slice(0, size).hex_encode() if result == WORKED else ""

# What friends see. Steam keeps each of them until it's told something else, and "" takes one away.
func tell(about: Dictionary[String, String]) -> void: for key in about: if steam: steam.setRichPresence(key, about[key])

# Whether there may be no keyboard, and nothing else on the screen: on a Steam Deck, or with Steam's own interface for a television
func is_big() -> bool: return steam != null and (steam.isSteamInBigPictureMode() or is_deck())
func is_deck() -> bool: return steam != null and OS.get_environment(DECK) == "1"

# Steam's own keyboard, next to where on the screen the text is. It types as if it was a real one.
func show_keyboard(beside: Rect2i, is_number: bool) -> void:
	if steam: steam.showFloatingGamepadTextInput(NUMBERS if is_number else ONE_LINE, beside.position.x, beside.position.y, beside.size.x, beside.size.y)

func hide_keyboard() -> void: if steam: steam.dismissFloatingGamepadTextInput()

# In the browser of Steam's overlay where there's no other to be seen. Whether that worked.
func show_page(address: String) -> bool:
	if not is_big() or not steam.isOverlayEnabled(): return false
	steam.activateGameOverlayToWebPage(address)
	return true
