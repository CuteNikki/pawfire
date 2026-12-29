shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Bushes where nobody can be behind them
#define SWAY
#define GIVE_WAY
#define SEASONAL
#define SAME_BEHIND
#define SNOWY
#define FADING
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
