shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Pines where nobody can be behind them
#define SWAY
#define TREE
#define SNOW_CAPPED
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
