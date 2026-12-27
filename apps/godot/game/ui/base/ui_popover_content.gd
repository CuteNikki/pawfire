class_name UiPopoverContent
extends VBoxContainer
# What's in a popover, as wide as it

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 2)
