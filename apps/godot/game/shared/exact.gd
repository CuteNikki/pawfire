class_name Exact
extends RefCounted
## The same as Godot's own, to the last digit on every device and on the server. Godot's may differ a little from one to the
## other, which is enough to grow another tree on an island. Everything here is made of nothing but sums, products and square
## roots, which are the same everywhere.

const TURN := PI * 2
const LN2 := 0.6931471805599453
## Some of the numbers below aren't written as in Pawfire: Godot reads those with many digits a little differently, and these
## are read as what Pawfire has.

## A quarter of a turn in two parts, for nothing to get lost when many of them are taken away.
const QUARTER := 1.5707963267341256
const QUARTER_REST := 6.07710050650619224932e-11
const HALF_PI := PI / 2


## The sine of an angle that is `quarters` further.
static func turned(x: float, quarters: int) -> float:
	var whole := floorf(x / HALF_PI + 0.5)
	var rest := x - whole * QUARTER - whole * QUARTER_REST
	var z := rest * rest
	var turn := (int(whole) + quarters) & 3
	var value: float
	if turn & 1:
		value = 1 - z / 2 + z * z * (
			4.16666666666666019037e-2 + z * (-1.38888888888741095749e-3 + z * (2.48015872894767294178e-5 + z * (
			-2.75573143513906633035e-7 + z * (2.087572321298174948e-9 - z * 1.135964755778819363e-11)))))
	else:
		value = rest + rest * z * (-1.66666666666666324348e-1 + z * (
			8.33333333332248946124e-3 + z * (-1.98412698298579493134e-4 + z * (2.75573137070700676789e-6 + z * (
			-2.505076025340686e-8 + z * 1.58969099521155010221e-10)))))
	return -value if turn & 2 else value


static func sin(x: float) -> float:
	return turned(x, 0)


static func cos(x: float) -> float:
	return turned(x, 1)


static func hypot(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


## By another name, or Godot would take its own one below.
static func _arc(x: float) -> float:
	if x < 0: return -_arc(-x)
	if x > 1: return PI / 2 - _arc(1 / x)
	# Half of the angle, twice, which leaves little to add up
	var small := x / (1 + sqrt(1 + x * x))
	small /= 1 + sqrt(1 + small * small)
	var z := small * small
	var sum := 0.0
	var n := 23
	while n > 0:
		sum = 1.0 / n - z * sum
		n -= 2
	return 4 * small * sum


static func atan2(y: float, x: float) -> float:
	if x > 0: return _arc(y / x)
	if x < 0: return _arc(y / x) + (-PI if y < 0 else PI)
	if y == 0: return 0.0
	return PI / 2 if y > 0 else -PI / 2


## For numbers below 1, or not much above.
static func exp(x: float) -> float:
	if x < -40: return 0.0
	var doubled := floorf(x / LN2 + 0.5)
	var rest := x - doubled * LN2
	var sum := 1.0
	var n := 14
	while n > 0:
		sum = 1 + (rest / n) * sum
		n -= 1
	return sum * pow(2.0, doubled)
