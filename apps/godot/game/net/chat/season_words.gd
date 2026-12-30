class_name SeasonWords
# Everything the game says about a season.
#   name
#   about: what it's like, for picking it in the chat
#   turned: what someone did who picked it
#   began: the news, when it came by itself
#   now: the answer to which season it is

# What there was before these, and goes on once they're over, which is no news
const GOES_ON := { valentines = "winter", easter = "spring", halloween = "fall", newyear = "christmas" }

const WORDS := {
	spring = { name = "Spring", about = "Trees in blossom", turned = "turned it into spring", began = "Spring is here", now = "It's spring" },
	summer = { name = "Summer", about = "Green all over", turned = "turned it into summer", began = "Summer is here", now = "It's summer" },
	fall = { name = "Fall", about = "Orange trees, and fallen leaves", turned = "turned it into fall", began = "Fall is here", now = "It's fall" },
	winter = { name = "Winter", about = "Snow everywhere", turned = "turned it into winter", began = "Winter is here", now = "It's winter" },
	valentines = {
		name = "Valentine's",
		about = "Hearts and balloons",
		turned = "turned it into Valentine's Day",
		began = "Valentine's Day is here",
		now = "It's Valentine's Day",
	},
	easter = {
		name = "Easter",
		about = "A tree full of eggs, and more in the grass",
		turned = "turned it into Easter",
		began = "Easter is here",
		now = "It's Easter",
	},
	pride = {
		name = "Pride",
		about = "Rainbows everywhere",
		turned = "turned it into Pride",
		began = "Pride Month is here",
		now = "It's Pride Month",
	},
	halloween = {
		name = "Halloween",
		about = "Pumpkins, bats and a few ghosts",
		turned = "turned it into Halloween",
		began = "Halloween is here",
		now = "It's Halloween",
	},
	christmas = {
		name = "Christmas",
		about = "Winter with lights and a tree",
		turned = "turned it into Christmas",
		began = "Christmas time is here",
		now = "It's Christmas time",
	},
	newyear = {
		name = "New Year",
		about = "Christmas in gold, with fireworks at night",
		turned = "turned it into New Year's Eve",
		began = "New Year's Eve is here",
		now = "It's New Year",
	},
}

# The news when another season came by itself, or nothing if it only goes on
static func news(before: String, season: String) -> String: return "" if GOES_ON.get(before) == season else WORDS[season].began
