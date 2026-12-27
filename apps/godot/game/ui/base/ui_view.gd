class_name UiView
extends UiBox
# A part of the interface with a life of its own: `render` says what's in it, and is asked again whenever `props` or anything
# that it watches changes.

var props := {}:
	set(next):
		if next == props: return
		props = next
		rerender()

var _is_queued := false
var _is_rendered := false

# What's in it: see H
func render() -> Variant: return null
# Once it's there for the first time
func mounted() -> void: pass
# After everything has its place
func placed() -> void: pass

func _enter_tree() -> void:
	super()
	if _is_rendered: return
	_is_rendered = true
	# What's in it goes by what it's in itself, which has its style by now
	H.fill(self, render())
	mounted()

# Has it made anew before the next frame is drawn
func rerender() -> void:
	if _is_queued or not is_inside_tree() or not Ui.root: return
	_is_queued = true
	Ui.root.queue(self)

func rerender_now() -> void:
	_is_queued = false
	if is_inside_tree(): H.fill(self, render())

# Makes it anew whenever one of these changes in the state of the game
func watch(...names: Array) -> void:
	var on_change := func(name: StringName) -> void: if name in names: rerender()
	UiState.the.changed.connect(on_change)
	tree_exiting.connect(func() -> void: UiState.the.changed.disconnect(on_change), CONNECT_ONE_SHOT)
