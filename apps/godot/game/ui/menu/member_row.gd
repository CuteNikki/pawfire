class_name MemberRow
extends UiView
# Someone in the player's party. Props: member, run(action), join(target)

var _is_open := false

func mounted() -> void:
	watch(&"party", &"channels", &"phase", &"is_moving", &"volumes")
	watch_screen()

func _open(on: bool) -> void:
	_is_open = on
	rerender()

func _promote() -> void:
	_open(false)
	props.run.call(Ui.game.promote_member.bind(props.member.id))

func render() -> Variant:
	var state := UiState.the
	var member: Dictionary = props.member
	var is_you: bool = state.party.get("you") == member.id
	var can_decide: bool = state.party.get("leader") == state.party.get("you") and not is_you
	var has_voice: bool = not state.channels.party.is_empty() and not is_you
	return People.row(member, {
		&"status": "You" if is_you else Status.of_member(member),
		&"mark": People.badge(&"crown", "Leads the party") if state.party.get("leader") == member.id else null,
		&"buttons": [
			People.short(&"log-in", "Join", func() -> void: props.join.call(CampList.target_of(member.camp)), state.is_busy(), "Join " + member.name, not state.is_in_menu()) if not is_you and not member.player and member.camp else null,
			People.more_button(member.name, _open.bind(not _is_open)) if can_decide or has_voice else null,
		],
		&"below": [
			People.volume(member.id, member.name) if has_voice else null,
			People.buttons([People.small(&"crown", "Make leader", _promote, { &"is_rash": true }), People.small(&"user-minus", "Remove", func() -> void: props.run.call(Ui.game.remove_member.bind(member.id)), { &"is_rash": true })]) if can_decide else null,
		] if _is_open else null,
	})
