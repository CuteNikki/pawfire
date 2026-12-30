extends Object
# What GodotSteam offers of Steam, as far as the game uses it, for tests. Nothing here talks to anyone.

signal join_game_requested(user: int, connect: String)
signal new_launch_url_parameters
signal get_ticket_for_web_api(auth_ticket: int, result: int, ticket_size: int, ticket_buffer: PackedByteArray)
signal steam_shutdown
signal floating_gamepad_text_input_dismissed

const WORKED := 1
const FAILED := 2

var id := 76561190000000001
var called := "Steamy"
var launched := ""
var is_there := true
var gives_tickets := true
# With Steam's interface for televisions, or on a Steam Deck
var is_big := false
# How the player got here: the number of the app that the game said it is
var app := -1
var tickets := 0
# Those that aren't over yet
var open_tickets: Array[int] = []
var presence: Dictionary[String, String] = {}
# Each time something was told
var tellings := 0
# What the keyboard on the screen is for: kind and where, or empty without one
var keyboard: Array = []
var pages: Array[String] = []
var _waiting: Array[Callable] = []

func steamInitEx(app_id: int, _embeds: bool) -> Dictionary:
	app = app_id
	return { status = 0, verbal = "" } if is_there else { status = 2, verbal = "Nobody there" }
func steamShutdown() -> void: is_there = false
func getSteamID() -> int: return id
func getPersonaName() -> String: return called
func getLaunchCommandLine() -> String: return launched

func run_callbacks() -> void:
	var due := _waiting.duplicate()
	_waiting.clear()
	for one: Callable in due: one.call()

# Who comes with it, for a server that believes that: longer than it is, as Steam's is
func getAuthTicketForWebApi(_identity: String) -> int:
	tickets += 1
	var number := tickets
	open_tickets.append(number)
	var words := str(id).to_utf8_buffer()
	_waiting.append(func() -> void: get_ticket_for_web_api.emit(number, WORKED if gives_tickets else FAILED, words.size(), words + PackedByteArray([0, 0, 0])))
	return number
func cancelAuthTicket(number: int) -> void: open_tickets.erase(number)

func setRichPresence(key: String, value: String) -> bool:
	tellings += 1
	if value: presence[key] = value
	else: presence.erase(key)
	return true

func isSteamInBigPictureMode() -> bool: return is_big
func isOverlayEnabled() -> bool: return true
func activateGameOverlayToWebPage(address: String) -> void: pages.append(address)
func showFloatingGamepadTextInput(kind: int, x: int, y: int, width: int, height: int) -> bool:
	keyboard = [kind, Rect2i(x, y, width, height)]
	return true
func dismissFloatingGamepadTextInput() -> bool:
	keyboard = []
	return true
