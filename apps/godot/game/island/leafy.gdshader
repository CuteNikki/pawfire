shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, cull_disabled;
// Trees with leaves where nobody can be behind them
#define SWAY
#define TREE
#define SHED
#define SEASONAL
#define SAME_BEHIND
#define SNOWY
#define BOTH_SIDES_CAST
#include "res://game/island/plant.gdshaderinc"
