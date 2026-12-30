class_name IslandPicker
extends UiView
# Picks the island of a camp. For one that's there already, `change` only hears about it once its owner has said that they're
# sure. Props: island, seed, is_new, change({ island, seed })

const ABOUT := { small = "Everything is close by.", medium = "With a lookout, a beach and a river.", large = "With two docks and smaller camps.", huge = "As big as everyone's island." }
# Digits of the largest seed
const LONGEST := 10
# The most of the screen that its map is high
const HIGH := 0.5

var _looked := {}
var _is_asking := false

func mounted() -> void: watch_screen()

func _ours() -> Dictionary: return { island = props.island, seed = int(props.seed) }
func _shown() -> Dictionary: return _looked if _looked else _ours()

func _show(picked: Dictionary) -> void:
	_looked = picked
	_is_asking = false
	if props.is_new: props.change.call(picked)
	rerender()

func _ask(on: bool) -> void:
	_is_asking = on
	rerender()

func _switch() -> void:
	_ask(false)
	props.change.call(_shown())

static func _is_seed(typed: String) -> bool: return typed.is_valid_int() and Camps.is_land_seed(typed.to_int())

# Such as 7 for 007, or "" if there's no such island
static func _seed_of(typed: String) -> String: return str(typed.to_int()) if _is_seed(typed) else ""

func _type_seed(typed: String) -> void:
	if typed: _show(_shown().merged({ seed = typed.to_int() }, true))
	else: rerender()

func render() -> Variant:
	var ours := _ours()
	var shown := _shown()
	var is_other := shown != ours
	var side := minf(Ui.room().y * HIGH, 400)
	var has_room := Ui.size.x > side * 1.5
	var button := func(words: String, does: Callable, more := {}) -> Dictionary: return H.button(words, more.get(&"kind", &"Outline"), does, { &"size_flags_horizontal": H.FILL }.merged(more.get(&"set", {})))
	return H.column([
		H.row(IslandPicture.of(shown.island, shown.seed, { &"compares": true, &"size_flags_horizontal": 0 if has_room else H.FILL }.merged({ &"custom_minimum_size": Vector2(side, side) } if has_room else {})), 0, { &"alignment": BoxContainer.ALIGNMENT_CENTER }),
		Rows.group("", [
			Rows.pick_row("Size", CampList.ISLAND_NAMES, Camps.ISLAND_SIZES, shown.island, func(island: String) -> void: _show(_shown().merged({ island = island }, true)), ABOUT[shown.island]),
			Rows.wide_row("Seed", H.of(SettledField, { &"shown": str(shown.seed), &"max_length": LONGEST, &"virtual_keyboard_type": LineEdit.KEYBOARD_TYPE_NUMBER, &"after": 0.6, &"accessibility_name": "Seed", &"cleans": _seed_of }, null, { &"settled": _type_seed }), "The same number always makes the same island, one of each size."),
		]),
		H.row([
			button.call("Another one", func() -> void: _show(_shown().merged({ seed = Camps.new_seed() }, true)), { &"set": { &"icon": &"dices" } }),
			button.call("Back to ours", func() -> void: _show(_ours()), { &"set": { &"icon": &"undo-2", &"is_off": not is_other } }) if not props.is_new else null,
		]),
		null if props.is_new else People.sure(
			"Everyone at the camp goes to this island right away. To get the one from now back, keep its seed: %d, %s." % [ours.seed, CampList.ISLAND_NAMES[ours.island].to_lower()],
			&"check", "Switch", _switch, _ask.bind(false),
		) if _is_asking and is_other else button.call("Use this island", _ask.bind(true), { &"kind": &"Primary", &"set": { &"icon": &"check", &"is_off": not is_other } }),
	], 16)
