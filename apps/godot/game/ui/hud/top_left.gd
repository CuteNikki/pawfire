class_name TopLeft
extends UiView
# What's at the top on the left while playing: how well the game runs, for those who want to know, and on phones that nobody sees the
# player. There's nothing to press here, so it's behind all that can be. Props: ui: GameUi

# What the chat has to leave free at the top for fingers
var high := 0.0

func mounted() -> void:
	watch(&"phase", &"channels", &"ghost")
	watch_screen()
	watch_settings(&"performance")
	props.ui.chat.opened.connect(func(_on: bool) -> void: rerender())

func render() -> Variant:
	if not Hud.is_playing(): return null
	var is_touch := Ui.device == &"touch"
	const EDGE := 12.0
	var edges := Hud.edges(EDGE if Ui.is_small() else 16.0, EDGE)
	if is_touch or Ui.is_narrow(): edges += Vector4(0, Hud.ROW + 8, 0, 0)
	var ghost: Variant = Hud.ghost() if is_touch else null
	return H.made(Hud.placed(edges, [ghost, H.view(Numbers, { &"edges": edges + Vector4(0, Hud.ROW + 8 if ghost else 0.0, 0, 0) })], Control.SIZE_SHRINK_BEGIN, Control.SIZE_SHRINK_BEGIN, H.THROUGH.merged({
		# The chat takes its place while someone types
		&"visible": not (is_touch and props.ui.chat.is_open),
	})), _measure)

# The chat goes below what's there on phones
func _measure(room: Control) -> void:
	var inner := room.get_child(0) as Control
	var tell := func() -> void:
		var least := inner.get_combined_minimum_size().y
		high = least + 8 if least else 0.0
		props.ui.place_chat()
	inner.minimum_size_changed.connect(tell)
	tell.call()
