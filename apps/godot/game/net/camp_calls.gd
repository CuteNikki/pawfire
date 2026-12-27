class_name CampCalls
extends RefCounted
# apps/game/src/camps.ts: which camps there are, the player's own, and which one is next. All that ask the server can be awaited.

const ADDRESS := "/api/camps"
const OWN := "/api/camps/mine"
# In the address of an invitation, and for the program: -- --camp=BCDFGH
const PARAMETER := "camp"
const NO_SUCH_CAMP := "There's no camp with that code. Codes have six letters and numbers."
# Instead of an answer
const UNREACHABLE := "unreachable"

var session: Session

func _init(its_session: Session) -> void: session = its_session

# Picks the camp to join next, { code, name: may be "" until the server has said so }, or everyone's with an empty one. It's
# still that one the next time.
func set_target(target: Dictionary) -> void:
	if target == session.target: return
	session.update({ target = target })
	if target: session.storage.write(Storage.CAMP, target)
	else: session.storage.erase(Storage.CAMP)

func read_target() -> Dictionary:
	var saved := session.storage.read_part(Storage.CAMP)
	var code := Camps.parse_code(saved.get("code"))
	return { code = code, name = saved.name if saved.get("name") is String else "" } if code else {}

# Goes to the camp of the invitation that led here, or back to the last one
func start() -> void:
	var saved := read_target()
	var invited := session.browser.take_parameter(PARAMETER)
	var code := Camps.parse_code(invited)
	if invited and not code: session.update({ error = NO_SUCH_CAMP })
	set_target({ code = code, name = "" } if code and code != saved.get("code") else saved)
	if session.target: check(session.target.code, code != "")

# Finds out what the camp is called by now, and whether it's still there
func check(code: String, was_invited: bool) -> void:
	var camp: Variant = await find(code)
	if camp is String or session.target.get("code") != code: return
	set_target({ code = code, name = camp.name } if camp else {})
	if not camp and was_invited: session.update({ error = NO_SUCH_CAMP })

# What to send to others for them to join
func invite_to(code: String) -> String: return "%s/?%s=%s" % [session.api.origin, PARAMETER, code]

# What's in an answer, null if there's no such thing, or UNREACHABLE
func found(answer: Dictionary) -> Variant:
	if answer.status == HTTPClient.RESPONSE_NOT_FOUND: return null
	return answer.body if Api.is_fine(answer) and answer.body is Dictionary else UNREACHABLE

# The camp with this code, as it's listed, null if there's none, or UNREACHABLE
func find(code: String) -> Variant: return found(await session.api.ask("GET", "%s/%s" % [ADDRESS, code]))

# What there is to go to, or UNREACHABLE
func list() -> Variant: return found(await session.api.ask("GET", ADDRESS))

# The player's own camp, null if they have none, or UNREACHABLE
func read_own() -> Variant: return found(await session.api.ask("GET", OWN))

# Changes it, for those who are there as well. `changes` are events for the sky, see CampSky. Whether it worked.
func change_own(details: Dictionary, changes: Array) -> bool:
	var body := { changes = changes }
	if details: body.details = details
	return await session.api.change("PUT", OWN, body)

# Makes the player's own camp, with what they changed about its sky. Empty when it didn't work.
func make(details: Dictionary, changes: Array) -> Dictionary: return await session.api.send("POST", ADDRESS, { details = details, changes = changes })
