class_name CatchesPage
extends UiView
# Everything there is to catch, and what the player has caught of it

const COLUMN := 150.0

func mounted() -> void:
	watch(&"catches")
	watch_screen()

static func _day(at: float) -> String:
	var date := CampTime.local_date(at)
	return "%s %d, %d" % [ModerationCalls.MONTHS[date.month - 1], date.day, date.year]

func _fact(label: String, value: String) -> Dictionary:
	return H.row([H.label(label, &"Small", { &"size_flags_horizontal": H.FILL }), H.label(value, &"SmallInk")], 4)

func _entry(find: String) -> Dictionary:
	var caught: Dictionary = UiState.the.catches.get(find, {})
	return H.keyed(find, H.column([
		H.of(FindPicture, { &"props": { &"find": find, &"is_known": not caught.is_empty(), &"total": Collection.total_of(caught) if caught else 0 } }),
		H.label(Collection.name_of_find(find) if caught else "???", &"Bold" if caught else &"MutedBold", { &"accessibility_name": "" if caught else "Not caught yet" }),
		[_fact("Smallest", "%s cm" % Texts.of_number(caught.smallest)), _fact("Biggest", "%s cm" % Texts.of_number(caught.biggest)), _fact("First", _day(caught.first))] if caught else null,
	], 3, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": 0 }))

func render() -> Variant:
	var width := minf(Ui.size.x, Menu.WIDTHS[&"catches"] if not UiState.the.is_in_menu() else Menu.HOME.x)
	return UiScroll.around(H.grid(clampi(floori(width / COLUMN), 2, 4), Collection.FINDS.map(_entry), 12, { &"theme_override_constants/v_separation": 16, &"size_flags_horizontal": H.FILL }))
