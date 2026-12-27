class_name CatchesPage
extends UiView
# Everything there is to catch, and what the player has caught of it

# From how much room on there are how many next to each other
const COLUMNS := { 512.0: 4, 320.0: 3, 0.0: 2 }
# Around it, in the menu and next to that
const AROUND := 50.0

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
	], 4, { &"size_flags_horizontal": H.FILL, &"size_flags_vertical": 0 }))

func render() -> Variant:
	var width := minf(Ui.size.x - 24, Menu.WIDTHS[&"catches"] if not UiState.the.is_in_menu() else Menu.HOME.x) - AROUND
	var columns := 0
	for least: float in COLUMNS: if width >= least: columns = maxi(columns, COLUMNS[least])
	return UiScroll.around(H.grid(columns, Collection.FINDS.map(_entry), 12, { &"theme_override_constants/v_separation": 16, &"size_flags_horizontal": H.FILL }))
