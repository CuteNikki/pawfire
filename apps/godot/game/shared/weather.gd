class_name Weather
# packages/shared/src/sky/weather.ts. The weather at a camp is a dictionary, as the server sends it:
#   picked: what it stays, or null while it changes by itself
#   seed: any number, for each camp to get its own
#   length: how long each spell of it is, in ms
#   spell, since: a spell and when it began, on the server's clock in ms, for counting on from there. The first one is 0.
#   auroras: one of AURORAS
# A change of it is one of WEATHERS, "stop", "go", or "aurora" for northern lights, which take a clear night.

const WEATHERS: Array[String] = ["clear", "cloudy", "rain", "storm", "fog", "snow", "blizzard"]
# How often there are northern lights: on rare clear nights, every night in any weather, or never
const AURORAS: Array[String] = ["rare", "always", "never"]
# How long it stays the same before it may change in the beginning, in ms
const SPELL := 5 * 60000.0
# How often there's each kind, as shares of 1, in the order of WEATHERS
const CHANCES := {
	spring = [0.52, 0.2, 0.2, 0.03, 0.05, 0.0, 0.0],
	summer = [0.66, 0.16, 0.09, 0.07, 0.02, 0.0, 0.0],
	fall = [0.42, 0.22, 0.18, 0.04, 0.14, 0.0, 0.0],
	winter = [0.42, 0.18, 0.0, 0.0, 0.06, 0.27, 0.07],
}
# What nobody would see the fireworks in, so it only comes to New Year if someone picks it
const HIDES_FIREWORKS: Array[String] = ["fog", "blizzard"]
# Lightning comes at some time in each of these, or not at all, in ms
const LIGHTNING := { every = 8000.0, chance = 0.9, latest = 0.85 }
# How far away lightning may be, from 0 to 1, to strike right off the beach, and to be seen as more than a glow in the clouds
const STRIKES := { close = 0.28, seen = 0.7 }

static func is_weather(value: Variant) -> bool: return value is String and value in WEATHERS

static func is_auroras(value: Variant) -> bool: return value is String and value in AURORAS

static func spell_at(weather: Dictionary, now: float) -> int: return int(weather.spell) + floori((now - weather.since) / weather.length)

# What the weather is like when the server's clock says `now`
static func weather_at(weather: Dictionary, season: String, now: float) -> String:
	if weather.picked: return weather.picked
	var spell := spell_at(weather, now)
	# A camp opens in the sun
	if spell <= 0: return "clear"
	var left := PawRandom.new(int(weather.seed) + spell).next()
	var chances: Array = CHANCES[Season.nature_of(season)]
	for i in WEATHERS.size():
		left -= chances[i]
		if left < 0: return "clear" if season == "newyear" and WEATHERS[i] in HIDES_FIREWORKS else WEATHERS[i]
	return "clear"

# Makes its spells longer or shorter, beginning with the current one
static func set_spells(weather: Dictionary, length: float, now: float) -> Dictionary:
	return weather.merged({ length = length, spell = spell_at(weather, now), since = now }, true)

# The last lightning in a storm, the same for everyone at the camp. Empty if there was none, or else:
#   ago: how many ms ago it was
#   turn: in which direction from the middle of the island, in radians
#   far: from 0 right off the beach to 1 beyond the horizon
#   shape: any number, another one for each
static func lightning_at(weather: Dictionary, now: float) -> Dictionary:
	var slot := floori(now / LIGHTNING.every)
	var random := PawRandom.new(int(weather.seed) + slot * 7)
	if random.next() > LIGHTNING.chance: return {}
	var ago: float = now - (slot + random.next() * LIGHTNING.latest) * LIGHTNING.every
	if ago < 0: return {}
	var turn := random.next() * PI * 2
	return { ago = ago, turn = turn, far = random.next(), shape = slot }
