class_name MenuList
extends UiView
# What there is to open in a menu. Where not all of it fits, it's closer together, see UiSheet.

var is_tight := false

# At once, as the menu measures it right after that. Phones have everything that close already.
func tighten(on: bool) -> void:
	on = on and not Ui.is_small()
	if is_tight == on: return
	is_tight = on
	if not _is_rendered: return
	_rerender_now()
	# Going there and back changes nothing that a container would notice, but what's in it may have grown meanwhile
	queue_sort()
