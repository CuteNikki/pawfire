class_name NameCalls
extends RefCounted
# Finds out from the server whether a player or a camp can be called something, to say so where that's typed. The others never see a
# name with a hateful word either way, and which ones those are only the server knows.

const ADDRESS := "/api/name"
# What it says about the name of a camp like that when one is made or changed
const REFUSED := 422
const PROBLEM := "That name has a word that isn't allowed here. Pick another one."

var session: Session
# When to ask about the player's own, or 0
var due_at := 0.0

func _init(its_session: Session) -> void: session = its_session

func step(now: float) -> void:
	if due_at == 0 or now < due_at: return
	due_at = 0
	check(session.lobby.called())

# They typed another one, and may go on
func change() -> void:
	due_at = ServerClock.here() + Lobby.SETTLED
	session.update({ bad_name = "" })

func check(name: String) -> void:
	session.update({ bad_name = "" })
	if not name: return
	var answer := await session.api.send("POST", ADDRESS, { name = name })
	if answer.get("isAllowed") == false: refuse(name)

# Whoever tries the same one again is told again
func refuse(name: String) -> void:
	session.update({ bad_name = "" })
	session.update({ bad_name = name })
