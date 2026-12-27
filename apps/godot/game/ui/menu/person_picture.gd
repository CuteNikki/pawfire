class_name PersonPicture
extends Control
# The player's picture at Discord, or a sign for one

var side := 32.0:
	set(next):
		side = next
		custom_minimum_size = Vector2(side, side)

func _init() -> void:
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	# Discord's are a lot larger than they are shown
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _ready() -> void: UiState.the.changed.connect(_follow)
func _exit_tree() -> void: UiState.the.changed.disconnect(_follow)
func _follow(name: StringName) -> void: if name == &"person": queue_redraw()

func _draw() -> void:
	var middle := size / 2
	var address: Variant = UiState.the.person.get("picture")
	var picture := Ui.game.picture_at(address, queue_redraw) if address else null
	if picture:
		UiRound.draw_round(self, picture, middle, side / 2, Ui.color(&"accent"))
		return
	draw_circle(middle, side / 2, UiButton.behind(self, queue_redraw), true, -1, true)
	var icon := side / 2
	draw_texture_rect(UiIcon.of(&"user"), Rect2(middle - Vector2(icon, icon) / 2, Vector2(icon, icon)), false, Ui.color(&"foreground"))
