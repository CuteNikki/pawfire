class_name AskingRow
extends UiView
# Someone who wants to be friends. Props: one, run(action)

var _is_blocking := false

func mounted() -> void: watch_screen()

func _set_blocking(on: bool) -> void:
	_is_blocking = on
	rerender()

func render() -> Variant:
	var one: Dictionary = props.one
	var does := func(action: Callable) -> void: props.run.call(action.bind(one.id))
	return People.row(one, {
		&"buttons": People.more_button(one.name, _set_blocking.bind(not _is_blocking)),
		&"below": People.sure(People.block_question(one.name), &"ban", "Block", does.bind(Ui.game.block_friend), _set_blocking.bind(false)) if _is_blocking \
			else People.buttons([People.small(&"check", "Accept", does.bind(Ui.game.accept_friend), { &"kind": &"Primary", &"is_rash": true }), People.small(&"x", "Decline", does.bind(Ui.game.drop_friend), { &"is_rash": true })]),
	})

static func invite(one: Dictionary, run: Callable) -> Dictionary:
	return People.row(one, { &"below": People.buttons([
		People.small(&"headset", "Join party", func() -> void: run.call(Ui.game.join_party.bind(one.id, one.name, one.look)), { &"kind": &"Primary", &"is_rash": true }),
		People.small(&"x", "Decline", func() -> void: run.call(Ui.game.decline_party.bind(one.id)), { &"is_rash": true }),
	]) })
