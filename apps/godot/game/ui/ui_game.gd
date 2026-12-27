class_name UiGame
extends RefCounted
# What the interface asks the game to do: what session.ts, friends.ts and the like are for Pawfire's. This one only plays along,
# for trying the interface. The game has its own that extends it, and sets it as `Ui.game`. What it does shows in `UiState`.

# One of the interface's own sounds, by the name of its recipe
func play_sound(_name: StringName) -> void: pass

# --- Settings
func open_benchmark() -> void: pass
# Shakes the controller or the phone for a moment
func buzz() -> void: pass
func can_vibrate() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_android")
# Returns whether it worked
func change_privacy(changes: Dictionary) -> bool:
	UiState.the.change({ &"privacy": UiState.the.privacy.merged(changes, true) })
	return true
