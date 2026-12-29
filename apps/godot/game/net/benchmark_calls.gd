class_name BenchmarkCalls
extends RefCounted
# Sharing what the benchmark found with those who make the game, and reading that as one of them. Nothing says who it was. All of these
# can be awaited.

const ADDRESS := "/api/benchmarks"

var session: Session

func _init(its_session: Session) -> void: session = its_session

# Packed, as the server doesn't take anything that large otherwise
static func packed(text: String) -> String: return Marshalls.raw_to_base64(text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))

# Whether it's there now
func share(text: String) -> bool: return await session.api.change("POST", ADDRESS, { report = packed(text) })

# The newest first, each { id, at, start: its first lines }, or null if that didn't work
func read() -> Variant: return (await session.api.send("GET", ADDRESS)).get("benchmarks")

# All of one, or nothing if that didn't work
func read_one(id: String) -> String: return (await session.api.send("GET", "%s/%s" % [ADDRESS, id])).get("report", "")

func drop(id: String) -> bool: return await session.api.change("DELETE", "%s/%s" % [ADDRESS, id])
