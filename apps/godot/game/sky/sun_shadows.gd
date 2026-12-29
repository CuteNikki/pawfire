class_name SunShadows
extends DirectionalLight3D
# The shadows of the sun or the moon, around the player (layered-shadow.ts, and the settings in sky.ts). Its light itself comes from
# `game/light.gdshaderinc`. As in Pawfire there are two layers: a fine one close by, and one that reaches further. There they are
# squares around the player. Godot splits up what the camera sees, so the splits here go along with how far away the player is.

# How far around the player there are shadows, in metres, and how far the fine ones go, whichever distance is picked
const REACH := 26.0
const FINE := 3.25
# Fine shadows go over into the others within so many metres. It would be a line across them otherwise. How is in `light.gdshaderinc`.
const CHANGES := 2.6
const DISTANCES := { near = 0.6, usual = 1.0, far = 1.7 }
# With fewer pixels to them, simple ones would be too coarse all the way
const SIMPLE_REACH := 0.7
# How many pixels both layers have together, up and down. Twice as many take a graphics card three times as long, and soft edges
# look smoother than those would.
const PIXELS := { "static": 4096, "simple": 2048, "fine": 4096 }
# What moves is on this layer (20), and not in static shadows
const MOVING := 1 << 19
# The camera goes closer and further away. Splits only follow in steps this large, as shadows shimmer with every change.
const STEP := 1.15
# Edges shimmer all the time it turns, so it only does once the shadow of something `TALL` moved on by `MOVED`, both in metres: now
# and then at noon, and with every frame while the sun is low
const TALL := 6.0
const MOVED := 0.02
# Shadows get weaker from this part of the way on
const FADES := 0.85
# Only far sides cast shadows, so those are moved towards the sun: shadows touch what they are of, and dark sides have no stripes
const BIAS := -0.3
const NORMAL_BIAS := 0.6
# Vulkan always has the near sides cast them, which are moved the other way, or they would be in their own shadow
const NEAR_BIAS := 0.05
const NEAR_NORMAL_BIAS := 1.0

# Clouds spread the light of the sun, so shadows fade with how much of the sky they cover, from here to there, until this much of them is
# left. That keeps what stands on the ground from floating. Where nothing was in the way of the sun, nothing changes.
const CLOUDED := Vector2(0.1, 0.95)
const CLOUDED_LEFT := 0.45
# In steps this small, which nobody sees
const FADE_STEP := 0.004

const MODE := DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS

var reach := REACH
var kind := ""
# Where the shadow of something 1 m tall ended when it last turned
var tip := Vector2.INF
var _split := 0.0

func _init() -> void:
	directional_shadow_mode = MODE
	directional_shadow_blend_splits = true
	directional_shadow_fade_start = FADES
	# The far sides of things cast them, as in three.js, so what's lit has none of its own on it
	shadow_reverse_cull_face = true
	shadow_bias = NEAR_BIAS if ScreenColors.are_needed() else BIAS
	shadow_normal_bias = NEAR_NORMAL_BIAS if ScreenColors.are_needed() else NORMAL_BIAS
	set_kind("simple", "usual")

func set_kind(shadows: String, distance: String) -> void:
	kind = shadows
	tip = Vector2.INF
	reach = REACH * DISTANCES[distance] * (SIMPLE_REACH if shadows == "simple" else 1.0)
	shadow_enabled = shadows != "off"
	if not shadow_enabled: return
	shadow_caster_mask = 0xffffffff & ~Lamps.CASTS
	if shadows == "static": shadow_caster_mask &= ~(MOVING | Animal.IS_ONE | Animal.HAS_LIGHT)
	# A millimetre is fine enough for how deep they are, and it's half of the memory
	RenderingServer.directional_shadow_atlas_set_size(PIXELS[shadows], true)
	# The same for every setting, only softer on a computer than on a phone: each quality takes shaders of its own
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if Settings.is_phone() else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

# `overcast` is how much of the sky is covered, from 0 to 1
func fade(overcast: float) -> void:
	var left := snappedf(lerpf(1.0, CLOUDED_LEFT, smoothstep(CLOUDED.x, CLOUDED.y, overcast)), FADE_STEP)
	if shadow_opacity != left: shadow_opacity = left

# `way` is that to the sun, and `player` who they are around
func follow(way: Vector3, player: Vector3, camera: Camera3D) -> void:
	if not shadow_enabled: return
	var next := Vector2(way.x, way.z) / maxf(way.y, 0.01)
	if not tip.is_finite() or next.distance_to(tip) * TALL >= MOVED:
		tip = next
		# On its side: its finer pixels go along with the light, where shadows are drawn out on the ground
		global_basis = Basis.looking_at(-way, Vector3.UP) * Basis(Vector3.BACK, PI / 2)
	var away := camera.global_position.distance_to(player)
	var fine := pow(STEP, ceilf(log(away + FINE) / log(STEP)))
	var farthest := pow(STEP, ceilf(log(away + reach) / log(STEP)))
	# Godot has it that share of the way between where the camera sees first and last
	var split := camera.near + fine / farthest * (farthest - camera.near)
	if split != _split:
		_split = split
		RenderingServer.global_shader_parameter_set(&"shadow_split", Vector2(split, CHANGES))
	if directional_shadow_max_distance == farthest and directional_shadow_split_1 == fine / farthest: return
	directional_shadow_max_distance = farthest
	directional_shadow_split_1 = fine / farthest
