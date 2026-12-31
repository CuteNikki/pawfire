class_name CampTeam
# packages/shared/src/camps/camp-team.ts: whom the owner of a camp picks to help with it, which has nothing to do with Moderation, as
# that is about the whole game. What someone is at a camp is one of RANKS, or "" for those who only visit.
# What the server says about a camp to its owner and its camp moderators:
#   campModerators: [{ id, name, look }]
#   events: [{ id, at, action: one of ACTIONS, by: { name, look }, whom: { name, look, isGuest } or null, edits }], the last ones
#       first, and `more` if there are older ones
# An edit is { what, before, after }: a part of the camp, see HistoryWords, what it was, and what it is since then.

const OWNER := "owner"
const CAMP_MODERATOR := "camp-moderator"
# How many an owner can pick
const MOST := 10

# What someone in `players` is at this camp
static func rank_of(player: Dictionary) -> String:
	if player.get("isOwner"): return OWNER
	return CAMP_MODERATOR if player.get("isCampModerator") else ""

# Whether someone can send someone else out of a camp: owners anyone, and those who help them only visitors
static func may_act(mine: String, theirs: String) -> bool:
	return theirs != OWNER if mine == OWNER else mine == CAMP_MODERATOR and not theirs
