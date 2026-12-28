class_name StaffHistory
extends PastView
# What everyone who looks after the whole game did

const ALL := "all"
const KINDS := { all = "All", players = "Bans", reports = "Reports", unseen = "Unseen", others = "Others" }
# How long nobody has to type before it's searched, in seconds
const SETTLED := 0.3

var _kind := ALL
var _typed := ""
var _name := ""
var _keystroke := 0

func _pick(kind: String) -> void:
	_kind = kind
	rerender()
	_ask_anew()

func _type(text: String) -> void:
	_typed = text
	_keystroke += 1
	var mine := _keystroke
	await get_tree().create_timer(SETTLED).timeout
	if mine != _keystroke or _typed.strip_edges() == _name: return
	_name = _typed.strip_edges()
	_ask_anew()

func _read(before: String) -> Dictionary:
	var answer := await Ui.game.read_staff_history("" if _kind == ALL else _kind, _name, before)
	return { events = answer.events, next = answer.next if answer.next else "" } if answer else {}

func _entry(event: Dictionary) -> Dictionary:
	var said := HistoryWords.staff_event(event)
	return entry(event.by, null, event.at, said[0], event.edits, said[1])

func _nothing() -> String: return "Nothing like that." if _name or _kind != ALL else "Nothing yet."

func _above() -> Variant:
	return H.column([
		H.text("What game moderators and developers did in the last year, about the whole game.", &"Muted"),
		Rows.group("", [
			Rows.pick_row("Show", KINDS, [ALL] + Moderation.HISTORY_KINDS, _kind, _pick),
			Rows.inset(H.of(UiField, { &"shown": _typed, &"placeholder_text": "Search by name", &"accessibility_name": "Search the history" }, null, { &"typed": _type })),
		]),
	])
