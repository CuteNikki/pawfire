class_name GameUi
extends UiRoot
# All of the interface. The game adds it above the world, and sets `Ui.game` before.

var menu := Menu.new()
var chat := ChatBox.new()

func _ready() -> void:
	chat.props = { &"edges": Vector4(16, 72, 16, 16), &"place": Vector2(0, 1) }
	add_child(chat)
	chat.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

# One of the menu's pages, or its list
func show_page(page: StringName) -> void: menu.show_page(page)

func _unhandled_input(event: InputEvent) -> void:
	if UiState.the.is_in_menu() or menu.page != &"": return
	if event.is_action_pressed(&"ui_cancel") or event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		menu.show_page(&"list")
