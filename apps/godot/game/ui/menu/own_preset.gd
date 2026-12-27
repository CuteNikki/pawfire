class_name OwnPreset
extends UiRound
# A character that the player saved, with a button to remove it in its corner

signal dropped

var number := 0:
	set(next):
		number = next
		tooltip_text = "Yours, number %d" % next
		accessibility_name = tooltip_text

func _ready() -> void:
	super()
	const SIDE := 24.0
	var drop := UiButton.new()
	drop.theme_type_variation = &"SmallRound"
	drop.icon = UiIcon.of(&"x")
	drop.tooltip_text = "Remove"
	drop.accessibility_name = "Remove number %d" % number
	drop.top_level = false
	add_child(drop)
	drop.least = Vector2(SIDE, SIDE)
	drop.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	drop.position += Vector2(4, -4)
	drop.pressed.connect(dropped.emit)

func _take_in(_child: Node) -> void: pass
