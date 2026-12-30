class_name DiscordWords
# What a player is doing at a camp, or where they are if it's nothing special, in a few words for their friends at Discord

const ELSEWHERE := "Exploring the island"
const FIRE := "Around the campfire"
# From how far away on something is close, in metres from its edge
const CLOSE := 4.0
# How far those places reach that aren't only one thing in the middle, in metres
const REACH: Dictionary[StringName, float] = { &"flowers": Spot.FLOWERS.reach - CLOSE, &"birches": Spot.BIRCHES.reach - CLOSE, &"stones": Spot.STONES.away }
const PLACES: Dictionary[StringName, String] = {
	&"lookout": "Up at the lookout", &"grove": "At the camp in the grove", &"meadow": "At the camp in the meadow", &"cove": "At the camp by the cove",
	&"isle": "Out on the isle", &"oldTree": "Under the old tree", &"stones": "At the stone circle", &"spring": "By the hot spring",
	&"flowers": "In the flower field", &"birches": "In the birch wood", &"wreck": "By the wreck", &"lighthouse": "By the lighthouse",
}

# `game` is what they play at a table, or empty, and `player` is as in `Session.players`
static func words(land: Land, at: Vector3, player: Dictionary, game := "") -> String:
	if game: return "Playing " + BoardGames.GAME_NAMES[game].to_lower()
	if player.get("fishing"): return "Fishing"
	if player.get("snack"): return "Cooking over the fire"
	if land.in_spring(at.x, at.y, at.z) > 0: return "In the hot spring"
	# Where the water carries them, it's under their chin, with or without a floatie. Whoever flies or jumps is further up.
	if at.y < 0 and land.is_deep(at.x, at.z, at.y): return "Swimming"
	var deck := land.deck_at(at.x, at.z)
	if deck and deck.kind == &"dock": return "On the dock"
	var best := ELSEWHERE
	var least := CLOSE
	for one: Point in [land.fires[0]] + land.hangouts + land.spots:
		var kind: StringName = one.kind if one is Hangout or one is Spot else &""
		var reach: float = one.clearing if one is Hangout else REACH.get(kind, Spot.PLACES[kind].room if one is Spot else land.clearing)
		var away := Exact.hypot(at.x - one.x, at.z - one.z) - reach
		if away >= least: continue
		least = away
		best = PLACES.get(kind, FIRE)
	return best
