class_name UiView
extends MarginContainer
# A part of the interface with a life of its own: `render` says what's in it, and is asked again whenever `props` or anything
# that it watches changes.

var props := {}:
	set(next):
		if next == props: return
		props = next
		rerender()

var _is_queued := false
var _is_rendered := false
# Whether something may have changed while nobody saw it
var _is_old := false

# What's in it: see H
func render() -> Variant: return null
# Once it's there for the first time
func mounted() -> void: pass
# Each time it comes into sight, after that
func seen() -> void: pass
# Once it's out of sight. It may come back as it is: see UiKept.
func put_away() -> void: pass

func _enter_tree() -> void:
	if _is_rendered: return
	_is_rendered = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if H.later != null:
		H.later.append(_be_mounted)
		H.later.append(_make)
		return
	_make()
	_be_mounted()

func _make() -> void: if is_inside_tree(): H.fill(self, render())
func _be_mounted() -> void:
	if not is_inside_tree(): return
	mounted()
	_is_mounted = true
	if is_visible_in_tree(): seen()
var _is_mounted := false

func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or not _is_mounted or not is_inside_tree(): return
	if is_visible_in_tree():
		if _is_old: _rerender_now()
		seen()
	else:
		_is_old = true
		put_away()

# Has it made anew before the next frame is drawn, or once somebody sees it
func rerender() -> void:
	if _is_queued or not is_inside_tree(): return
	var around := get_parent() as CanvasItem
	if _is_mounted and around and not around.is_visible_in_tree():
		_is_old = true
		return
	_is_queued = true
	_rerender_now.call_deferred()

func _rerender_now() -> void:
	_is_queued = false
	_is_old = false
	if is_inside_tree(): H.fill(self, render())

# Makes it anew whenever one of these changes in the state of the game
func watch(...names: Array) -> void: _follow(UiState.the.changed, func(name: StringName) -> void: if name in names: rerender())
func watch_settings(...names: Array) -> void:
	_follow(Settings.the.changed, func(name: StringName) -> void: if name in names or not names: rerender())
# Or when the size of the screen does, or what the player uses
func watch_screen() -> void: _follow(Ui.root.changed, rerender)

func _follow(from: Signal, does: Callable) -> void:
	from.connect(does)
	tree_exiting.connect(func() -> void: from.disconnect(does), CONNECT_ONE_SHOT)
