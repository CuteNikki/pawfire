class_name PersonPicture
extends UiView
# The player's picture at Discord, or a sign for one. Props: side.

func mounted() -> void: watch(&"person")

func render() -> Variant:
	var side: float = props.side
	var address: Variant = UiState.the.person.get("picture")
	var picture := Ui.game.picture_at(address, rerender) if address else null
	return H.panel(&"Circle", [
		H.of(TextureRect, { &"texture": picture, &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_COVERED }) if picture else H.icon(&"user", side / 2),
	], { &"custom_minimum_size": Vector2(side, side), &"clip_children": Control.CLIP_CHILDREN_AND_DRAW, &"size_flags_horizontal": H.MIDDLE, &"size_flags_vertical": H.MIDDLE })
