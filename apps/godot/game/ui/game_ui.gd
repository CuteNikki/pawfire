class_name GameUi
extends UiRoot
# All of the interface. The game adds it above the world, and sets `Ui.game` before.

var hud := Hud.new()
var top_left := TopLeft.new()
var chat := ChatBox.new()
var menu := Menu.new()
var asking := AskingDialog.new()
var photo := Photo.new()
var _pad := PadInput.new()
var _chat_button := ChatButton.new()
# What takes the place of the menu and the chat for a while, such as the benchmark, or null
var instead: Control:
	set(next):
		instead = next
		menu.is_unasked = false
		for part: Control in [menu, chat, _chat_button]: part.visible = next == null

func _ready() -> void:
	_pad.ui = self
	add_child(_pad)
	for part: UiView in [hud, top_left]: part.props = { &"ui": self }
	photo.props = { &"ui": self }
	place_chat()
	_chat_button.props = { &"ui": self }
	for part: Control in [top_left, AboveWorld.prompts, hud, chat, menu, _chat_button, asking, photo]:
		add_child(part)
		part.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(PhoneFields.new())
	add_child(UiLetters.new())
	changed.connect(place_chat)
	chat.opened.connect(func(_on: bool) -> void: place_chat())
	UiState.the.changed.connect(_follow_state)

func _exit_tree() -> void:
	super()
	UiState.the.changed.disconnect(_follow_state)
	# They are there for as long as the program, and the next one may take them
	remove_child(AboveWorld.prompts)

func _follow_state(name: StringName) -> void:
	if name in [&"phase", &"party"]: place_chat()
	if name == &"phase" and _was_in_menu != UiState.the.is_in_menu():
		if menu.page: menu.close()
		# Those at the camp don't read it anymore. What was typed is still there when it's opened again.
		if not _was_in_menu and not ChatTalk.is_for_anywhere(): chat.close()
	_was_in_menu = UiState.the.is_in_menu()
var _was_in_menu := true

# One of the menu's pages, or its list
func show_page(page: StringName) -> void: menu.show_page(page)

# --- What is open

# Whatever is on top and goes by the keys, or a controller, or null
func layer() -> Control:
	if instead: return instead
	if UiState.the.asking: return asking
	if UiPopover.opened: return UiPopover.opened
	# Others have a keyboard for the chat, and can go on walking meanwhile, but only the sticks do that: see PadInput
	if chat.is_open and Ui.device == &"pad" and (Ui.game.has_screen_keyboard() or UiState.the.is_in_menu()): return chat
	return menu if menu.page or UiState.the.is_in_menu() else null

# Whether the keys are for something else than playing
func is_covered() -> bool:
	return menu.page != &"" or not UiState.the.asking.is_empty() or hud.has_wheel() or chat.is_open

# Whoever has a wheel open can still walk
func has_keys() -> bool: return menu.page != &"" or not UiState.the.asking.is_empty()

# Whether the player looks at their character
func is_dressing() -> bool: return not UiState.the.asking and not UiPopover.opened and (menu.page == &"character" or UiState.the.is_in_menu())

# For a controller, what's on top first. The button for the menu closes all of it.
func go_back(is_all := false) -> void:
	if instead: instead.call(&"go_back")
	elif UiState.the.asking: asking.close()
	elif UiPopover.opened: UiPopover.opened.close()
	elif chat.is_open: chat.close()
	elif is_all and not UiState.the.is_in_menu(): menu.close()
	elif menu.page: menu.back()

# Whether it's what opens the chat next to the menu that the game opens with
func is_beside_menu(one: Control) -> bool: return _chat_button.is_ancestor_of(one)

func _input(event: InputEvent) -> void:
	super(event)
	if KeyFocus.takes(event, self): get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if UiState.the.is_in_menu() or is_covered() or not event.is_action_pressed(&"ui_cancel"): return
	get_viewport().set_input_as_handled()
	UiState.the.change({ &"is_photo": false })
	menu.show_page(&"list")

# --- Where the chat is

# Bottom left while playing, below the buttons at the top for fingers, and in the other corner of the menu that the game opens with
func place_chat() -> void:
	const EDGE := 16.0
	const ROW := 64.0
	const PARTY := 72.0
	# Wide enough for both next to each other
	const BESIDE_HINT := 1000.0
	var small := 12.0
	if UiState.the.is_in_menu():
		chat.props = { &"edges": Ui.safe + Vector4(EDGE, ROW, EDGE, EDGE), &"place": Vector2(1, 0 if Ui.is_narrow() else 1) }
	elif Ui.device == &"touch":
		chat.props = { &"edges": Ui.safe + Vector4(small, ROW + maxf(top_left.high, hud.above_chat()), PARTY if UiState.the.party_others() else small, small), &"place": Vector2.ZERO }
	# In a narrow window it's above the hint, or it would be in front of it
	else: chat.props = { &"edges": Vector4(EDGE, ROW, EDGE, EDGE if chat.is_open or Ui.size.x > BESIDE_HINT else maxf(EDGE, hud.below_chat())), &"place": Vector2(0, 1) }
	if not chat.is_inside_tree(): return
	# On phones it's in front of that menu. While playing there's only something to read as long as it's closed, which never covers what
	# there is to press in the world.
	_put_below(_chat_button if UiState.the.is_in_menu() else menu if chat.is_open else AboveWorld.prompts)

# The chat, right behind that one
func _put_below(front: Control) -> void:
	var there := front.get_index() - int(chat.get_index() < front.get_index())
	if chat.get_index() != there: move_child(chat, there)
