extends "res://tests/checks.gd"
# Looks, saves, collections, fish, food, camps, privacy and text, against Pawfire's (tools/compare/looks.ts)

func run() -> void:
	var wanted: Dictionary = expected("looks")
	for one: Array in wanted.randomLooks: is_equal(Looks.random_look(PawRandom.new(int(one[0])).next), one[1], "random look %s" % one[0])
	for one: Dictionary in wanted.parsed:
		is_equal(Looks.parse_look(one.value), or_empty(one.look), "look %s" % str(one.value))
		is_equal(Looks.parse_saved_look(one.value), or_empty(one.saved), "saved look %s" % str(one.value))
		if one.known: is_equal(Looks.known_look(one.value), one.known, "known look %s" % str(one.value))
	# One that says nothing about a part would leave the player's own there
	for species: String in Presets.ALL: for one: Dictionary in Presets.ALL[species]: is_equal(Looks.parse_look(one.look), one.look, "all of the preset " + one.name)
	for one: Array in wanted.older: is_equal(Looks.older_look(one[0]), one[1], "look for an older server")
	for one: Array in wanted.lyings: is_equal([one[0], Looks.lie_down(one[0]), Looks.is_lying(one[0]), Looks.is_lasting(one[0])], one, "lying")
	for one: Dictionary in wanted.catches:
		var caught := Fish.pick_catch(PawRandom.new(int(one.seed)).next)
		is_equal([caught, Collection.find_of(caught), Collection.name_of(caught), Cooking.is_edible(caught)], [one.caught, one.find, one.name, one.edible], "catch")
	for one: Dictionary in wanted.collections:
		is_equal(Collection.join_collections(one.one, one.other), one.joined, "joined collections")
		is_equal(Collection.is_same_collection(one.one, one.other), one.same, "same collection")
	for one: Dictionary in wanted.added: is_equal(Collection.add_catch(one.before, one.caught, "aaaaaaaa", 77), one.after, "added catch")
	for one: Array in wanted.collectionsRead: is_equal(Collection.parse_collection(one[0]), one[1], "collection %s" % str(one[0]))
	for one: Dictionary in wanted.saves:
		is_equal(Saves.is_same_save(one.mine, one.theirs), one.same, "same save")
		is_equal(Saves.join_kept(one.mine.kept, one.theirs.kept), one.kept, "joined characters")
		is_equal(Saves.merge_saves(one.base, one.mine, one.theirs, "mine"), one.here, "merged save, mine")
		is_equal(Saves.merge_saves(one.base, one.mine, one.theirs, "theirs"), one.there, "merged save, theirs")
	for one: Array in wanted.savesRead: is_equal(Saves.parse_save(one[0]), or_empty(one[1]), "save %s" % str(one[0]))
	for one: Dictionary in wanted.snacks:
		is_near(Cooking.doneness(one.snack, one.now), one.done, "how far it is")
		is_equal([Cooking.stage_of(one.snack, one.now), Cooking.describe_snack(one.snack, one.now)], [one.stage, one.words], "snack")
	for one: Array in wanted.codes: is_equal(Camps.parse_code(one[0]), one[1] if one[1] != null else "", "code %s" % str(one[0]))
	for one: Array in wanted.camps: is_equal(Camps.parse_details(one[0]), or_empty(one[1]), "details %s" % str(one[0]))
	for one: Array in wanted.privacy: is_equal([Privacy.parse_privacy_changes(one[0]), Privacy.parse_privacy(one[0])], [one[1], one[2]], "privacy")
	for one: Array in wanted.texts: is_equal(Texts.clean_text(one[0], one[1]), one[2], "text '%s' to %s" % [one[0], one[1]])
	for one: Dictionary in wanted.aims:
		var aim: Variant = SnowballRules.aim_at(at(one.from), at(one.to))
		if one.aim == null: is_true(aim == null, "too far to throw")
		else: is_true(aim is Vector3 and aim.distance_to(at(one.aim)) < 1e-3, "aim: got %s, wanted %s" % [aim, one.aim])
	for one: Dictionary in wanted.flights:
		is_true(SnowballRules.flight_at(at(one.from), at(one.velocity), one.since).distance_to(at(one.at)) < 1e-4, "flight")
		is_equal(SnowballRules.may_hit(at(one.from), at(one.velocity), one.since, at(one.to)), one.may, "may hit")
		is_equal(SnowballRules.can_throw(at(one.from), at(one.velocity), at(one.from) + Vector3(0, one.since - SnowballRules.HIGH, 0)), one.can, "can throw")
	var constants: Dictionary = wanted.constants
	var mine := {
		LOOKS_VERSION = Looks.VERSION, COAT_COLORS = Looks.COAT_COLORS, EYE_COLORS = Looks.EYE_COLORS, NOSE_COLORS = Looks.NOSE_COLORS, BLUSH_COLORS = Looks.BLUSH_COLORS, CLOTH_COLORS = Looks.CLOTH_COLORS, EMOTES = Looks.EMOTES, EMOTE_SECONDS = Looks.EMOTE_SECONDS, SPECIES_COATS = Looks.SPECIES_COATS, HAT_COLORS = Looks.HAT_COLORS, GLASSES_COLORS = Looks.GLASSES_COLORS, FACE_COLORS = Looks.FACE_COLORS, CLOTHES_COLORS = Looks.CLOTHES_COLORS, BACK_COLORS = Looks.BACK_COLORS,
		CATCH_INFO = Fish.CATCH_INFO, FINDS = Collection.FINDS, TABLES = TableRules.TABLES, TABLE = TableRules.TABLE, EVERYONES_CAMP = Camps.EVERYONES_CAMP, LIMITS = GameRules.LIMITS, REASONS = Moderation.REASONS,
		BAN_HOURS = Moderation.BAN_HOURS, MEASURES = Moderation.MEASURES, GAME_NAMES = BoardGames.GAME_NAMES, DANCE_MOVES = Protocol.DANCE_MOVES, CHATS = Protocol.CHATS, HOLIDAYS = {},
	}
	for season in Season.SEASONS: mine.HOLIDAYS[season] = Season.nature_of(season)
	for constant: String in constants: is_equal(mine[constant], constants[constant], constant)

func or_empty(value: Variant) -> Dictionary: return value if value is Dictionary else {}

func at(place: Dictionary) -> Vector3: return Vector3(place.x, place.y, place.z)
