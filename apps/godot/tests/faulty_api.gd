extends Api
# A connection on which some answers take long or never arrive. `goes_wrong` says how, by what was asked.

const Self := preload("res://tests/faulty_api.gd")

# "GET /api/account" and the like: how long the answer takes, in seconds, or &"lost" if it never arrives, &"nowhere" if the question
# doesn't either, or &"page" if the network answers instead, with a page to sign in to it
var goes_wrong := {}

static func give(session: Session, its_faults: Dictionary) -> Self:
	var api := Self.new(session.storage, session.api.origin)
	api.goes_wrong = its_faults
	api.cookies = session.api.cookies.duplicate()
	session.add_child(api)
	session.api = api
	return api

func ask(method: String, path: String, body: Variant = null, more: Dictionary = {}) -> Dictionary:
	var given: Variant = goes_wrong.get("%s %s" % [method, path])
	var how: StringName = given if given is StringName else &""
	var cookies_before := cookies.duplicate()
	var answer := { status = UNREACHED, bytes = PackedByteArray(), body = null }
	if how in [&"nowhere", &"page"]:
		await get_tree().process_frame
		if how == &"page": answer.merge({ status = HTTPClient.RESPONSE_OK, bytes = "<html>".to_utf8_buffer() }, true)
		return answer
	var said := await super(method, path, body, more)
	if given is float: await get_tree().create_timer(given).timeout
	if not how: return said
	cookies = cookies_before
	return answer
