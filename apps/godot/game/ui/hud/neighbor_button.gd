class_name NeighborButton
extends Above
# Whoever is close enough to do something with, in place of their name. Props: open(wheel)

func mounted() -> void:
	super()
	watch(&"neighbor", &"friends", &"players")

static func _is_blocked() -> bool: return Ui.game.relation_to(UiState.the.neighbor.get("id", "")) == "blocked"
static func treat() -> String: return "" if _is_blocked() else str(UiState.the.neighbor.get("treat", ""))
static func waits() -> bool: return UiState.the.neighbor.get("open", false) and not _is_blocked()

# Which of these it is, and whose, or ""
static func asks() -> String:
	var id := str(UiState.the.neighbor.get("id", ""))
	return "treat " + id if treat() else "hug " + id if waits() else ""

# Takes what they hold out, or hugs them. Returns whether they wait for one of these.
static func accept() -> bool:
	if asks() and not KeyTurns.accept.counts(): return true
	if treat(): Ui.game.accept_food()
	elif waits(): Ui.game.touch("hug")
	else: return false
	return true

func render() -> Variant:
	var neighbor := UiState.the.neighbor
	if not neighbor: return null
	# Someone is waiting for this, so it's one press away
	return H.column([
		pill(KeyCap.action(&"accept", &"east", &"KeyCapRound"), "Take " + treat() if treat() else "Hug", accept, &"utensils" if treat() else &"heart", &"PillOn") if treat() or waits() else null,
		pill(KeyCap.action(&"interact", &"north", &"KeyCapRound"), neighbor.name, props.open.bind(&"interact")),
	], 4)
