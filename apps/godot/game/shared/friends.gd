class_name Friends
# packages/shared/src/people/friends.ts. Someone with an account, as others know them by the character they last played, is
#   id: of the two of them, not of the other's account
#   name, look: null before they have saved a character
#   player: their id at the camp, while whoever asks is there too
# A friend also has:
#   isOnline: false as well for those who don't want it seen
#   inMenu: whether they are in the menu that the game opens with, and at no camp
#   camp: { code, name }, unless it's only for those with an invite, or they don't want it seen
#   invites: whether they've asked whoever asks to come there
#   inParty: whether they are in the same party, or have been invited to it, and `member`, their id in it
#   takesCampInvites, takesPartyInvites, takesWhispers
# What the server says about someone's friends:
#   friends: those who are online first
#   asking: who wants to be friends, and hasn't got an answer yet
#   asked: whom they've asked themselves. They don't hear about a no.
#   blocked: those also have isGuest, as it only lasts a day then
#   unheard: { their id at the camp: that of the block }, also if they came back as a guest
#   muted: the ids of everyone whose voice they don't want to hear, at the same camp and in the same party
# News are { kind: "asked", "accepted", "online" or "invited", name, look, camp }.

# How many friends someone can have, together with those they've asked
const MOST_FRIENDS := 100
