class_name CampHistory
extends PastView
# What the owner of a camp and its camp moderators did there. Props: camp, see CampTeamCalls

func _read(before: String) -> Dictionary:
	var answer := await Ui.game.read_camp_history(props.camp, before)
	if not answer: return {}
	return { events = answer.events, next = answer.events[-1].id if answer.more and answer.events else "" }

func _entry(event: Dictionary) -> Dictionary: return entry(event.by.name, event.by.look if event.by.look else {}, event.at, HistoryWords.camp_event(event), event.edits)
func _about() -> Variant: return H.text("What happened at this camp in the last 90 days. Only its owner and its camp moderators see it.", &"Muted")
func _nothing() -> String: return "Nothing yet. What you and your camp moderators change is here then."
