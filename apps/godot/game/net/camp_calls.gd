class_name CampCalls
extends RefCounted
# Which camps there are, the player's own, and which one is next. All that ask the server can be awaited.

const ADDRESS := "/api/camps"
const OWN := "/api/camps/mine"
# In the address of an invitation, and for the program: -- --camp=BCDFGH
const PARAMETER := "camp"
# There, instead of a code
const EVERYONES := "everyone"
# What the server does with a link: it leads to the program if that's open, and else to the game's page with the parameter
const LINK := "/join"
const NO_SUCH_CAMP := "There's no camp with that code. Codes have six letters and numbers."
# Why there's no new one. An older server can't make any.
const NO_NEW_CODE := "That didn't work. Try again in a moment."
const MANY_CODES := "Your camp just got a few new codes already. Try again in an hour."
# Instead of an answer
const UNREACHABLE := "unreachable"

var session: Session
# Whether an invitation led here, and nobody has gone there yet
var is_invited := false
# The code of the camp that they were at with an account they don't use anymore. While they are still there, it isn't the next one.
var left_behind := ""
# The code of the player's own camp, as the server said last, and how often it got another one from here
var own_code := ""
var _recoded := 0

func _init(its_session: Session) -> void: session = its_session

# Picks the camp to join next, { code, name: may be "" until the server has said so }, or everyone's with an empty one. It's
# still that one the next time.
func set_target(target: Dictionary) -> void:
	if target.get("code") == left_behind: left_behind = ""
	if target == session.target: return
	session.update({ target = target })
	if target: session.storage.write(Storage.CAMP, target)
	else: session.storage.erase(Storage.CAMP)

# They are at this camp by now, so the next time it's that one again, by the name it has now. Not where nobody sees them: going back
# there from the menu, everyone would.
func be_at(about: Dictionary) -> void:
	if session.ghost.hidden: return
	if about.code != left_behind: left_behind = ""
	set_target({} if about.code == null or left_behind else { code = about.code, name = about.name })

# Without the account, the next camp is everyone's again, unless anyone can find the last one and may go there
func leave_behind() -> void:
	var code: String = session.target.get("code", "")
	if not code: return
	var camp: Variant = session.camp.about if session.camp.get("about", {}).get("code") == code else await find(code)
	if session.target.get("code") != code or camp is Dictionary and camp.isPublic and not camp.get("accountsOnly", false): return
	set_target({})
	left_behind = code

func read_target() -> Dictionary:
	var saved := session.storage.read_part(Storage.CAMP)
	var code := Camps.parse_code(saved.get("code"))
	return { code = code, name = saved.name if saved.get("name") is String else "" } if code else {}

# Goes to the camp of the invitation that led here, or back to the last one
func start() -> void:
	var saved := read_target()
	var invited := session.browser.take_parameter(PARAMETER)
	if not invited and session.steam: invited = session.steam.invited_to()
	var code := Camps.parse_code(invited)
	is_invited = code != "" or invited == EVERYONES
	if invited == EVERYONES: saved = {}
	elif invited and not code: session.update({ error = NO_SUCH_CAMP })
	set_target({ code = code, name = "" } if code and code != saved.get("code") else saved)
	if session.target: check(session.target.code, code != "")

# Finds out what the camp is called by now, and whether it's still there
func check(code: String, was_invited: bool) -> void:
	var camp: Variant = await find(code)
	if camp is String or session.target.get("code") != code: return
	set_target({ code = code, name = camp.name } if camp else {})
	if not camp and was_invited: session.update({ error = NO_SUCH_CAMP })

# From a link that was opened in the browser while the program is there already
func go(event: Dictionary) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_move_to_foreground()
	if session.stand_in: return
	var to := {} if event.camp.code == null else { code = event.camp.code, name = event.camp.name }
	if session.is_in_menu(): session.join(to)
	elif to.get("code") != session.camp.about.code or session.is_moving: session.move_to_camp(to)

# The same with only what's in an invitation, as Steam has it
func go_to(invited: String) -> void:
	var code := Camps.parse_code(invited)
	var camp: Variant = { code = null } if invited == EVERYONES else await find(code) if code else null
	if camp is String: camp = { code = code, name = "" }
	if camp: go({ camp = camp })
	else: session.update({ error = NO_SUCH_CAMP })

# What to send to others for them to join, or for everyone's camp with an empty code
func invite_to(code: String) -> String: return session.api.origin + LINK + ("?%s=%s" % [PARAMETER, code] if code else "")

# What's in an answer, null if there's no such thing, or UNREACHABLE
func found(answer: Dictionary) -> Variant:
	if answer.status == HTTPClient.RESPONSE_NOT_FOUND: return null
	return answer.body if Api.is_fine(answer) and answer.body is Dictionary else UNREACHABLE

# The player's own camp has this code by now. If it's where they go next, that's how they get there. They may have changed it elsewhere.
func be_owned(own: Variant) -> void:
	var code: String = own.code if own else ""
	if own_code and code and code != own_code and session.target.get("code") == own_code: set_target({ code = code, name = own.name })
	own_code = code

# Has the player's own camp, { code, name }, get another code, and whoever has the one before can't come with it anymore. Returns what went
# wrong, or "".
func recode(own: Dictionary) -> String:
	var answer := await session.api.ask("POST", OWN + "/code", { code = own.code })
	if answer.status == HTTPClient.RESPONSE_TOO_MANY_REQUESTS: return MANY_CODES
	var code := Camps.parse_code(answer.body.get("code")) if Api.is_fine(answer) and answer.body is Dictionary else ""
	if not code: return NO_NEW_CODE
	_recoded += 1
	own_code = own.code
	be_owned({ code = code, name = own.name })
	return ""

# What was asked for before the camp got another code may still have the one from before
func _read(path: String) -> Variant:
	var count := _recoded
	var answer: Variant = found(await session.api.ask("GET", path))
	return answer if count == _recoded else await _read(path)

# The camp with this code, as it's listed, null if there's none, or UNREACHABLE
func find(code: String) -> Variant: return found(await session.api.ask("GET", "%s/%s" % [ADDRESS, code]))

# What there is to go to, or UNREACHABLE
func list() -> Variant:
	var answer: Variant = await _read(ADDRESS)
	if answer is Dictionary: be_owned(answer.get("mine"))
	return answer

# The player's own camp, null if they have none, or UNREACHABLE
func read_own() -> Variant: return await _read(OWN)

# Changes it, for those who are there as well. `changes` are events for the sky, see CampSky. Whether it worked.
func change_own(details: Dictionary, changes: Array) -> bool:
	var body := { changes = changes }
	if details: body.details = details
	return Api.is_fine(await _name_it("PUT", OWN, body))

# Makes the player's own camp, with what they changed about its sky. Empty when it didn't work.
func make(details: Dictionary, changes: Array) -> Dictionary:
	var answer := await _name_it("POST", ADDRESS, { details = details, changes = changes })
	return answer.body if Api.is_fine(answer) and answer.body is Dictionary else {}

# A camp can't be called everything
func _name_it(method: String, path: String, body: Dictionary) -> Dictionary:
	session.update({ bad_name = "" })
	var answer := await session.api.ask(method, path, body)
	if answer.status == NameCalls.REFUSED: session.names.refuse(body.details.name)
	return answer
