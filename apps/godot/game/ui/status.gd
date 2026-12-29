class_name Status
# Where friends and those in the party are, in words

static func of_friend(friend: Dictionary) -> String:
	if not friend.isOnline: return "Offline"
	if friend.inMenu: return "In the menu"
	if friend.player: return "Here with you"
	# At a private camp, or they don't want it seen
	if not friend.camp: return "Online"
	return ("Invites you to " if friend.invites else "At ") + friend.camp.name

static func of_member(member: Dictionary) -> String:
	if not member.isOnline: return "Away for a moment"
	if member.inMenu: return "In the menu"
	if member.player: return "Here with you"
	# A private one, or they don't want it seen
	return "At " + member.camp.name if member.camp else "At another camp"
