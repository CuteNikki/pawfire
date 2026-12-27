class_name ActingView
extends UiView
# A page that does things which may not work, and says so on top of it: `run` one of UiGame's that tell whether they did

var has_failed := false
# What was the last line of the chat when it opened. Whatever went wrong since then is news.
var _since := _last_key()

static func _last_key() -> int: return UiState.the.chat[-1].key if UiState.the.chat else -1

# Returns whether it worked, for those who want to know
func run(action: Callable) -> bool:
	has_failed = false
	rerender()
	var worked: bool = await action.call()
	has_failed = not worked
	rerender()
	return worked

# The chat says more about it, but is behind the menu that the game opens with
func _wrong() -> String:
	var state := UiState.the
	if not state.is_in_menu() or not state.chat: return ""
	var last: Dictionary = state.chat[-1]
	if last.key <= _since or last.tone != "error": return ""
	return "".join(last.parts.map(func(part: Dictionary) -> String: return part.text))

func problem(usual := "That didn't work. Check your connection and try again.") -> Variant:
	var wrong := _wrong()
	var words := (wrong if wrong else usual) if has_failed else UiState.the.error
	return H.text(words, &"Problem") if words else null
