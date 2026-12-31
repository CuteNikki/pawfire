class_name Cooking
# packages/shared/src/play/cooking.ts. Something on a stick is { food: one of FOODS or something they caught, since: when it went
# over the fire, taken: when it was taken off or null, on the server's clock in ms }.

# What there is to put on a stick, for everyone and as often as they like
const FOODS: Array[String] = ["marshmallow", "bread", "sausage", "corn", "mushroom"]
# What happens to it over a fire, one after the other
const STAGES: Array[String] = ["raw", "warm", "golden", "dark", "burning"]
# When each begins, where 1 is just right
const STAGE_STARTS := { raw = 0.0, warm = 0.5, golden = 0.85, dark = 1.4, burning = 1.85 }
# How many seconds it takes to be just right
const SECONDS := { marshmallow = 9.0, bread = 15.0, sausage = 13.0, corn = 14.0, mushroom = 11.0, fish = 14.0 }
const EDIBLE: Array[String] = ["minnow", "perch", "mackerel", "tuna"]
# How close to the middle of the fire someone has to be to cook on it, in metres
const COOK_REACH := 2.0
# How close someone has to be to light a fire, in metres
const KINDLE_REACH := 3.5
# How long someone can take what's offered to them, in ms
const OFFER_TIME := 30000.0
const STAGE_WORDS := { raw = "raw", warm = "warm", golden = "golden", dark = "dark", burning = "burnt" }

# From when on it fries, how quickly there's more of that the browner it gets, and how uneven it is, from 0 to 1
const FRIES_FROM := 0.1
const FRIES := 18.0
const FRIES_UNEVENLY := 0.35
const FRIES_WAVES := 2.4

# Nobody eats a boot, or their Blåhaj
static func is_edible(caught: Dictionary) -> bool: return caught.kind in EDIBLE

# How far it is at a moment, where 1 is just right. Off the fire it stays the way it is.
static func doneness(snack: Dictionary, now: float) -> float:
	var seconds: float = SECONDS[snack.food if snack.food is String else "fish"]
	var until: float = now if snack.taken == null else float(snack.taken)
	return maxf(0, until - snack.since) / 1000 / seconds

# How many bits of it have fried by then. They come one by one, more and more of them, and never as regular as a clock.
static func fried_at(done: float) -> int:
	var all := FRIES * maxf(0.0, minf(done, STAGE_STARTS.burning) - FRIES_FROM) ** 2
	return floori(all + FRIES_UNEVENLY * sin(all * FRIES_WAVES))

static func stage_at(done: float) -> String:
	for i in range(STAGES.size() - 1, 0, -1): if done >= STAGE_STARTS[STAGES[i]]: return STAGES[i]
	return STAGES[0]

static func stage_of(snack: Dictionary, now: float) -> String: return stage_at(doneness(snack, now))

static func is_food(value: Variant) -> bool: return value is String and value in FOODS

# What it is and how it turned out, such as "golden marshmallow"
static func describe_snack(snack: Dictionary, now: float) -> String:
	return "%s %s" % [STAGE_WORDS[stage_of(snack, now)], snack.food if snack.food is String else Collection.name_of(snack.food).to_lower()]
