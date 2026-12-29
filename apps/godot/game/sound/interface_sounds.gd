class_name InterfaceSounds
extends RefCounted
# What buttons and menus sound like (interface.ts): `InterfaceSounds.play(name)` for whatever the interface asks for, by the names
# of `SoundRecipes`. It takes care that what belongs together is only heard once.

# Within this long, in ms
const SAME := 120
# What comes with a click is heard that much earlier at most, in ms: nobody clicks twice in that time
const AT_ONCE := 20
# The mouse can cross a whole menu in a moment, which isn't to rattle, in ms
const TICKS_APART := 100

# When a click was heard, and a menu that opened or closed
static var _clicked_at := -SAME
static var _menu_at := -SAME
static var _ticked_at := -TICKS_APART

static func play(name: StringName) -> void:
	name = StringName(String(name).to_snake_case())
	var now := Time.get_ticks_msec()
	match name:
		# Not for what just came up under the mouse
		&"tick":
			if now - maxi(_menu_at, _clicked_at) <= SAME or now - _ticked_at < TICKS_APART: return
			_ticked_at = now
		# Once it's done, as a menu that opens or closes with it is heard instead
		&"click":
			_click.call_deferred(now)
			return
		&"switch_on", &"switch_off": _clicked_at = now
		&"open", &"close":
			# The click for it has already been heard
			if now - _clicked_at <= SAME: return
			_menu_at = now
	Sounds.play(name)

static func _click(began: int) -> void:
	# A switch has its own
	if maxi(_menu_at, _clicked_at) >= began - AT_ONCE: return
	_clicked_at = began
	Sounds.play(&"click")
