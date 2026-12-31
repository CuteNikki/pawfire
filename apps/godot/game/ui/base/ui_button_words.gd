class_name UiButtonWords
extends HBoxContainer
# An icon and words in the middle of a button, in its colors and its font

var icon := &"":
	set(next):
		icon = next
		if _icon: _icon.icon = next
var words := "":
	set(next):
		words = next
		if _label: _label.text = next
# Cut off where there's no more room
var is_cut := false

var _icon := UiIcon.new()
var _label := Label.new()

func _init() -> void:
	alignment = ALIGNMENT_CENTER
	add_child(_icon)
	add_child(_label)

func _enter_tree() -> void:
	# It may become another kind of button, which Godot only tells that one, and before it knows its new colors
	get_parent().theme_changed.connect(_follow, CONNECT_DEFERRED)
	_follow()

func _exit_tree() -> void: get_parent().theme_changed.disconnect(_follow)

func _notification(what: int) -> void: if what == NOTIFICATION_THEME_CHANGED and not _is_following: _follow()

# What it sets on itself is a change of the theme, too
var _is_following := false

func _follow() -> void:
	var button := get_parent() as Button
	if button == null: return
	_is_following = true
	_icon.icon = icon
	_icon.color = &""
	_icon.side = button.get_theme_constant(&"icon_max_width")
	_icon.self_modulate = button.get_theme_color(&"font_color")
	add_theme_constant_override(&"separation", button.get_theme_constant(&"h_separation"))
	_label.text = words
	_label.add_theme_font_override(&"font", button.get_theme_font(&"font"))
	_label.add_theme_font_size_override(&"font_size", button.get_theme_font_size(&"font_size"))
	_label.add_theme_color_override(&"font_color", button.get_theme_color(&"font_color"))
	_is_following = false
