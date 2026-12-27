class_name UiLength
# Reads lengths as CSS writes them, such as calc(100dvh-2rem). One is x pixels and y times whatever it's a share of.

const NONE := Vector2(INF, 0)

static func is_set(length: Vector2) -> bool: return length.x != INF

static func of(length: Vector2, whole: float) -> float: return length.x + (length.y * whole if length.y != 0.0 else 0.0)

static func read(text: String) -> Vector2:
	var reader := UiLength.new()
	reader.rest = text.replace("_", " ")
	return reader.sum()

var rest := ""

func skip() -> void: rest = rest.strip_edges(true, false)

func sum() -> Vector2:
	var total := product()
	while true:
		skip()
		if rest.begins_with("+"):
			rest = rest.substr(1)
			total += product()
		elif rest.begins_with("-"):
			rest = rest.substr(1)
			total -= product()
		else: break
	return total

func product() -> Vector2:
	var total := one()
	while true:
		skip()
		if rest.begins_with("*"):
			rest = rest.substr(1)
			var other := one()
			total = total * other.x if other.y == 0.0 else other * total.x
		elif rest.begins_with("/"):
			rest = rest.substr(1)
			total /= one().x
		else: break
	return total

func one() -> Vector2:
	skip()
	for name: String in ["calc(", "min(", "max(", "clamp(", "--spacing(", "env(", "("]:
		if not rest.begins_with(name): continue
		rest = rest.substr(name.length())
		if name == "env(":
			var end := rest.find(")")
			var edge := rest.left(end)
			rest = rest.substr(end + 1)
			match edge:
				"safe-area-inset-left": return Vector2(Ui.safe.x, 0)
				"safe-area-inset-top": return Vector2(Ui.safe.y, 0)
				"safe-area-inset-right": return Vector2(Ui.safe.z, 0)
			return Vector2(Ui.safe.w, 0)
		var all: Array[Vector2] = [sum()]
		skip()
		while rest.begins_with(","):
			rest = rest.substr(1)
			all.append(sum())
			skip()
		rest = rest.substr(1)
		match name:
			"min(": return all.reduce(func(a: Vector2, b: Vector2) -> Vector2: return a if a.x <= b.x else b)
			"max(": return all.reduce(func(a: Vector2, b: Vector2) -> Vector2: return a if a.x >= b.x else b)
			"clamp(": return Vector2(clampf(all[1].x, all[0].x, all[2].x), 0)
			"--spacing(": return all[0] * Ui.STEP
		return all[0]
	var at := 0
	while at < rest.length() and (rest[at] in "0123456789." or (at == 0 and rest[at] == "-")): at += 1
	var number := float(rest.left(at))
	rest = rest.substr(at)
	for unit: String in ["rem", "px", "dvh", "svh", "vh", "vw", "em", "%"]:
		if not rest.begins_with(unit): continue
		rest = rest.substr(unit.length())
		match unit:
			"rem", "em": return Vector2(number * Ui.REM, 0)
			"px": return Vector2(number, 0)
			"dvh", "svh", "vh": return Vector2(number * Ui.size.y / 100, 0)
			"vw": return Vector2(number * Ui.size.x / 100, 0)
			"%": return Vector2(0, number / 100)
	return Vector2(number, 0)
