class_name SunShadows
extends DirectionalLight3D
# The shadows of the sun or the moon, around the player (layered-shadow.ts, and the settings in sky.ts). Its light itself comes from
# `game/light.gdshaderinc`. As in Pawfire there are two layers: a fine one close by, and one that reaches further. There they are
# squares around the player. Godot splits up what the camera sees, so the splits here go along with how far away the player is.

# How far around the player there are shadows, in metres, and how much closer the fine ones end
const REACH := 26.0
const FINER := 4.0
const DISTANCES := { near = 0.6, usual = 1.0, far = 1.7 }
# With fewer pixels to them, simple ones would be too coarse all the way
const SIMPLE_REACH := 0.7
# How many pixels both layers have together, up and down
const PIXELS := { "static": 4096, "simple": 2048, "fine": 4096 }
# What moves is on this layer (20), and not in static shadows
const MOVING := 1 << 19
# The camera goes closer and further away. Splits only follow in steps this large, as shadows shimmer with every change.
const STEP := 1.25
# It only turns every so many seconds, as it does so too slowly to be seen, but edges shimmer all the time it does
const TURNS := 0.25
# Shadows get weaker from this part of the way on
const FADES := 0.85
# Only far sides cast shadows, so those are moved towards the sun: shadows touch what they are of, and dark sides have no stripes
const BIAS := -0.3
const NORMAL_BIAS := 2.0

var reach := REACH
var kind := ""
var age := INF

func _init() -> void:
	directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	directional_shadow_fade_start = FADES
	# The far sides of things cast them, as in three.js, so what's lit has none of its own on it
	shadow_reverse_cull_face = true
	shadow_bias = BIAS
	shadow_normal_bias = NORMAL_BIAS
	set_kind("simple", "usual")

func set_kind(shadows: String, distance: String) -> void:
	kind = shadows
	age = INF
	reach = REACH * DISTANCES[distance] * (SIMPLE_REACH if shadows == "simple" else 1.0)
	shadow_enabled = shadows != "off"
	if not shadow_enabled: return
	shadow_caster_mask = 0xffffffff & ~(MOVING | Animal.IS_ONE | Animal.HAS_LIGHT) if shadows == "static" else 0xffffffff
	# A millimetre is fine enough for how deep they are, and it's half of the memory
	RenderingServer.directional_shadow_atlas_set_size(PIXELS[shadows], true)
	var soft := RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if shadows == "simple" else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)

# `way` is that to the sun, and `player` who they are around
func follow(way: Vector3, player: Vector3, camera: Camera3D, seconds: float) -> void:
	if not shadow_enabled: return
	age += seconds
	if age >= TURNS:
		age = 0.0
		# On its side: its finer pixels go along with the light, where shadows are drawn out on the ground
		global_basis = Basis.looking_at(-way, Vector3.UP) * Basis(Vector3.BACK, PI / 2)
	var away := camera.global_position.distance_to(player)
	var fine := pow(STEP, ceilf(log(away + reach / FINER) / log(STEP)))
	var farthest := pow(STEP, ceilf(log(away + reach) / log(STEP)))
	if directional_shadow_max_distance == farthest and directional_shadow_split_1 == fine / farthest: return
	directional_shadow_max_distance = farthest
	directional_shadow_split_1 = fine / farthest
