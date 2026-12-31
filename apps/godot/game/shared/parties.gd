class_name Parties
# packages/shared/src/people/parties.ts. A party is
#   id
#   you, leader: which of the members this is for, and who takes the others along
#   members: [{ id: only of this party, name, look, player: their id at the camp or null, isOnline, inMenu, camp: { code, name } }]
#   isPublic: whether anyone can join it without an invite
#   comesAlong: whether the one this is for goes along when the leader goes to another camp
#   waiting: [{ name, player }], those who haven't answered yet
# One that anyone can join is { id, name: who leads it, look, size }, and an invite { id: of the party, name, look,
# player: their id at the camp or null, friend: the id of the friendship, if they are friends }.
# News are { kind: "invited", "joined", "left", "declined", "removed", "promoted", "called", "public", "private" or "ended",
# name, look, camp }.

# How many can be in a party
const PARTY_SIZE := 8
