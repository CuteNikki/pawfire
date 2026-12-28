extends SceneTree
# Whether everything that someone does is there when `Fidgets` is loaded before `Poses`, as they need each other. The other tests load
# them the other way around, and this one isn't built on `checks.gd` for the same reason.

func _initialize() -> void:
	var missing := PackedStringArray()
	for place in Fidgets.PLACES:
		for action: StringName in [Fidgets.standing(place), Fidgets.sitting(place)]: if not _is_all_there(action): missing.append(action)
	for action: StringName in Takes.LENGTHS: if not _is_all_there(action): missing.append(action)
	print("order.gd: %d missing %s" % [missing.size(), ", ".join(missing)])
	quit(1 if missing else 0)

static func _is_all_there(action: StringName) -> bool:
	var ways := Poses.ways_of(action)
	return not ways.is_empty() and ways.all(func(way: Callable) -> bool: return way.is_valid())
