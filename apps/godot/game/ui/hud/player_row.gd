class_name PlayerRow
extends UiView
# Someone at the camp, and what can be done about them. Props: id, whisper(id, name)

var _is_open := false

func mounted() -> void: watch(&"players", &"pings", &"friends", &"party", &"channels", &"muted", &"account", &"volumes", &"ghost")

func _open(on: bool) -> void:
	_is_open = on
	rerender()

# Does it, or asks once more, or for the reason, and there's nothing more to choose then
func _does(action: Callable) -> void:
	_open(false)
	action.call()

func _asks(about: String, id: String, name: String) -> Callable: return _does.bind(func() -> void: UiState.the.change({ &"asking": { about = about, id = id, name = name } }))

# What can be done about them, besides writing to them
func _actions(id: String, name: String) -> Variant:
	var state := UiState.the
	var relation := Ui.game.relation_to(id)
	var asked := Wheels.party_ask(id)
	# They'd learn from it that the player is there
	var is_unseen: bool = state.ghost.hidden
	var theirs: Variant = state.players[id].role
	var mine: Variant = state.my_role() if state.my_role() else null
	var rank := state.camp_rank()
	var may_send: bool = CampTeam.may_act(rank, state.camp_rank(id)) and not theirs
	# Null on older servers, which have none
	var is_helping: Variant = state.players[id].get("isCampModerator")
	var may_pick := rank == CampTeam.OWNER and is_helping != null
	return H.column([
		People.buttons([
			People.small(&"user-plus", Wheels.RELATIONS[relation][0], _does.bind(Ui.game.ask_player.bind(id, name)), { &"is_off": Wheels.RELATIONS[relation][1] or is_unseen }),
			People.small(&"headset", asked if asked else "Invite to party", _does.bind(Ui.game.invite_to_party.bind(id, name)), { &"is_off": asked != "" or relation == "blocked" or is_unseen }),
			People.small(&"undo-2", "Unblock", _does.bind(Ui.game.unblock_player.bind(id, name)), { &"is_rash": true }) if relation == "blocked" else null if theirs else People.small(&"ban", "Block", _asks("block", id, name)),
			People.small(&"flag", "Report", _asks("report", id, name)),
			People.small(&"door-open", "Send out", _asks("send-out", id, name)) if may_send else null,
			People.small(&"door-closed", "Keep out", _asks("keep-out", id, name)) if may_send else null,
		]),
		# Too many words for half of the list
		People.small(&"tent-tree", "Make camp moderator", _asks("camp-moderator", id, name)) if may_pick and not is_helping else null,
		People.small(&"user-minus", "Remove as camp moderator", _asks("drop-camp-moderator", id, name)) if may_pick and is_helping else null,
		People.buttons([
			People.small(&"navigation", "Go to", _does.bind(Ui.game.go_to.bind(id)), { &"is_rash": true }) if mine else null,
			People.small(&"gavel", "Warn or ban", _does.bind(func() -> void: UiState.the.change({ &"asking": { about = "measure", target = { player = id }, name = name, measure = "warn" } }))) if Moderation.outranks(mine, theirs) else null,
		]),
	])

func _icon(icon: StringName, label: String, about: String, does: Callable, is_off := false) -> Dictionary:
	return H.button("", &"IconButton", does, { &"icon": icon, &"tooltip_text": label, &"accessibility_name": about, &"is_off": is_off })

func render() -> Variant:
	var state := UiState.the
	var id: String = props.id
	if not state.players.has(id): return null
	var someone: Dictionary = state.players[id]
	var name: String = someone.name
	var is_blocked := Ui.game.relation_to(id) == "blocked"
	var has_voice: bool = not state.channels.near.is_empty()
	var is_muted := state.muted.has(id)
	var is_shared: bool = id != state.you and (WhoIsWho.is_shared(name, state.players.values().map(func(one: Dictionary) -> String: return one.name)) or WhoIsWho.is_like_friend(ChatTalk.whispered(id, name)))
	const PICTURE := 48.0
	return H.room(Vector4(6, 6, 6, 6), H.column([
		H.row([
			LookPicture.of(someone.look, PICTURE),
			H.column([
				UiSnug.of(People.name_of(name), [People.badge(&"crown", "Owns this camp") if someone.isOwner else null, People.camp_badge() if someone.get("isCampModerator") else null, People.role_badge(someone.role), People.badge(&"moon", "Away for a while", &"muted-foreground") if someone.get("afk") else null]),
				H.text(WhoIsWho.words({ id = id }, true), &"Small") if is_shared else null,
				ConnectionSign.of(id),
			], 0, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": H.MIDDLE }),
			H.panel(&"Reader", H.label("You", &"SmallBold"), { &"size_flags_vertical": H.MIDDLE }) if id == state.you else H.row([
				_icon(&"message-circle", "Whisper", "Whisper to " + name, props.whisper.bind(id, name), is_blocked),
				_icon(&"volume-x" if is_muted else &"volume-2", "Unmute" if is_muted else "Mute", "Mute " + name, Ui.game.set_muted.bind(id, name, not is_muted), is_blocked) if has_voice else null,
				People.more_button(name, _open.bind(not _is_open)) if state.account or has_voice else null,
			], 0, { &"size_flags_vertical": H.MIDDLE }),
		], 12),
		People.volume(id, name) if _is_open and has_voice else null,
		_actions(id, name) if _is_open and state.account else null,
		# They walk around meanwhile
		H.every(WhoIsWho.AGAIN, rerender) if is_shared else null,
	]))
