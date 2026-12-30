extends RefCounted
# Has Steam show the player's friends where they are, with "Join game" for those who may come along. It's what Discord shows as well, see
# CampStatus. That someone plays Pawfire is something Steam always shows, unless they hide it there.

const SteamLine := preload("res://game/net/steam/steam_line.gd")
# How it looks in the list of friends. The words for it are uploaded to Steam: tools/steam/presence.vdf
const DISPLAY := "#Camp"
# What Steam starts the game with for a friend who joins, or tells it while it runs: see `asked_for`
const COME := "-- --%s=%s"
# All that Steam may be told
const NOTHING: Dictionary[String, String] = {
	"steam_display": "", "status": "", "connect": "", "steam_player_group": "", "steam_player_group_size": "", "camp": "", "does": "", "here": "", "size": "",
}
# In ms, as many can come and go at once
const LOOKS_EVERY := 250
const TELLS_EVERY := 4_500

var line: SteamLine
var camp: CampStatus
var told := NOTHING
var _looks_at := 0
var _tells_at := 0

func _init(its_line: SteamLine, session: Session) -> void:
	line = its_line
	camp = CampStatus.new(session)

func step(now: int) -> void:
	if now < _looks_at or not line.is_open(): return
	_looks_at = now + LOOKS_EVERY
	camp.follow(now)
	var shown := presence()
	# What they don't want to be seen anymore goes right away
	if shown == told or now < _tells_at and shown != NOTHING: return
	_tells_at = now + TELLS_EVERY
	var changes: Dictionary[String, String] = {}
	for key in shown: if shown[key] != told[key]: changes[key] = shown[key]
	line.tell(changes)
	told = shown

func presence() -> Dictionary[String, String]:
	var seen := camp.seen() if Settings.of(&"discord") else {}
	if not seen: return NOTHING
	var shown: Dictionary[String, String] = NOTHING.duplicate()
	shown.merge({ "steam_display": DISPLAY, "status": "%s: %s" % [seen.name, seen.does], "camp": seen.name, "does": seen.does, "here": str(seen.here), "size": str(seen.size) }, true)
	if not seen.may_join: return shown
	var code := camp.code() if camp.code() else CampCalls.EVERYONES
	# Friends at the same camp are shown together
	shown.merge({ "steam_player_group": code, "steam_player_group_size": str(seen.here) }, true)
	if seen.has_room: shown["connect"] = COME % [CampCalls.PARAMETER, code]
	return shown

# The camp that a friend's `connect` leads to, or "" if it's anything else. Anyone can have Steam say whatever they like there.
static func asked_for(link: String) -> String:
	var found := RegEx.create_from_string("(?:^|\\s)--%s=([A-Za-z0-9]{1,16})(?:\\s|$)" % CampCalls.PARAMETER).search(link)
	return found.get_string(1) if found else ""
