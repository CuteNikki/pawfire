class_name LookPicture
extends UiView
# Someone's face in a circle. Props: look, side.

func render() -> Variant:
	var side: float = props.side
	var picture := Ui.game.picture_of(props.look, rerender) if props.look else null
	return H.panel(&"Circle", [
		H.of(TextureRect, { &"texture": picture, &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_COVERED }) if picture else H.icon(&"cat", side / 2),
	], { &"custom_minimum_size": Vector2(side, side), &"clip_children": Control.CLIP_CHILDREN_AND_DRAW, &"size_flags_horizontal": H.MIDDLE, &"size_flags_vertical": H.MIDDLE })
