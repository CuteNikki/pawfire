class_name ChatButton
extends UiView
# Opens the chat in the menu that the game opens with, for friends and the party. Props: ui: GameUi

func mounted() -> void:
	watch(&"phase", &"party", &"friends", &"chat")
	watch_screen()
	props.ui.chat.opened.connect(func(_on: bool) -> void: rerender())
	props.ui.menu.page_changed.connect(func(_page: StringName) -> void: rerender())

# Whether there's someone to write to, or something to read
static func is_useful() -> bool:
	var state := UiState.the
	return not state.party_others().is_empty() or state.friends.get("friends", []).any(func(one: Dictionary) -> bool: return one.isOnline and one.takesWhispers) \
		or state.chat.any(func(line: Dictionary) -> bool: return not line.from.is_empty())

func render() -> Variant:
	if not UiState.the.is_in_menu() or props.ui.chat.is_open or not is_useful(): return null
	const EDGE := 16.0
	return H.room(Ui.safe + Vector4(EDGE, EDGE, EDGE, EDGE), HudButton.of(&"message-circle", "Chat", &"", props.ui.chat.open, {
		&"opens_field": true,
		&"size_flags_horizontal": Control.SIZE_SHRINK_END, &"size_flags_vertical": Control.SIZE_SHRINK_BEGIN if Ui.is_narrow() else Control.SIZE_SHRINK_END,
	}), { &"mouse_filter": MOUSE_FILTER_IGNORE })
