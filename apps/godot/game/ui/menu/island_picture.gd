class_name IslandPicture
extends UiView
# An island from above. The one from before stays until the next one is drawn. Props: size, seed, side: 0 for as wide as there's room.

var _last: Texture2D

func render() -> Variant:
	var picture := Ui.game.picture_of_island(props.size, props.seed, rerender)
	if picture: _last = picture
	return H.of(AspectRatioContainer, { &"stretch_mode": AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT if not props.side else AspectRatioContainer.STRETCH_FIT, &"custom_minimum_size": Vector2(props.side, props.side) }, H.panel(&"Muted", [
		H.of(TextureRect, { &"texture": _last, &"expand_mode": TextureRect.EXPAND_IGNORE_SIZE, &"stretch_mode": TextureRect.STRETCH_KEEP_ASPECT_COVERED, &"modulate": Color(1, 1, 1, 1.0 if picture else 0.6) }),
	], { &"clip_children": Control.CLIP_CHILDREN_AND_DRAW }))
