class_name FriendRow
extends UiView
# A friend, and what to do with them. Props: friend, run(action), join(target), write()

# &"closed", &"open", &"remove" or &"block"
var _more := &"closed"
# The camp they were invited to
var _invited: Variant = false
# Whether they were asked to join the party just now
var _is_asked := false

func mounted() -> void:
	watch(&"phase", &"is_moving", &"camp", &"ghost")
	watch_screen()

func _show(more: StringName) -> void:
	_more = more
	rerender()

func _write() -> void:
	var friend: Dictionary = props.friend
	props.write.call()
	# `player` is only their id at the same camp
	UiState.the.write_to({ id = friend.player if friend.player else friend.id, name = friend.name, friend = friend.id })

func _invite(code: Variant) -> void:
	_invited = code
	rerender()
	if not await props.run.call(Ui.game.invite_friend.bind(props.friend.id)): _invited = false
	rerender()

func _ask() -> void:
	var friend: Dictionary = props.friend
	_is_asked = await props.run.call(Ui.game.invite_to_party.bind(friend.id, friend.name, friend.look))
	rerender()

func _buttons() -> Variant:
	var friend: Dictionary = props.friend
	var state := UiState.the
	var is_elsewhere: bool = friend.isOnline and not friend.player
	var here := state.about()
	var is_asked: bool = _is_asked and friend.inParty
	return People.buttons([
		People.small(&"log-in", "Join", func() -> void: props.join.call(CampList.target_of(friend.camp)), { &"kind": &"Primary", &"is_off": state.is_busy(), &"is_rash": not state.is_in_menu() }) if is_elsewhere and friend.camp else null,
		People.small(&"message-circle" if friend.takesWhispers else &"message-circle-off", "Message" if friend.takesWhispers else "No whispers", _write, { &"is_off": not friend.takesWhispers }) if state.phase != &"reconnecting" and friend.isOnline else null,
		People.small(
			&"tent",
			"No camp invites" if not friend.takesCampInvites else "Invited" if is_same(_invited, here.code) else "Invite here", _invite.bind(here.code),
			{ &"is_off": state.is_busy() or is_same(_invited, here.code) or not friend.takesCampInvites or state.ghost.hidden },
		) if is_elsewhere and here else null,
		People.small(
			&"headset",
			"Invited to party" if is_asked else "Invite to party" if friend.takesPartyInvites else "No party invites", _ask, { &"is_off": is_asked or not friend.takesPartyInvites or state.ghost.hidden },
		) if friend.isOnline and (not friend.inParty or is_asked) else null,
	])

func render() -> Variant:
	var friend: Dictionary = props.friend
	var below: Variant = null
	match _more:
		&"closed": below = _buttons()
		&"open": below = People.buttons([People.small(&"user-minus", "Remove friend", _show.bind(&"remove")), People.small(&"ban", "Block", _show.bind(&"block"))])
		&"remove": below = People.sure("Remove %s? You won't see each other here anymore." % friend.name, &"user-minus", "Remove", func() -> void: props.run.call(Ui.game.drop_friend.bind(friend.id)), _show.bind(&"closed"))
		&"block": below = People.sure(People.block_question(friend.name), &"ban", "Block", func() -> void: props.run.call(Ui.game.block_friend.bind(friend.id)), _show.bind(&"closed"))
	return People.row(friend, {
		&"status": Status.of_friend(friend), &"below": below,
		&"buttons": People.more_button(friend.name, _show.bind(&"open" if _more == &"closed" else &"closed")),
	})
