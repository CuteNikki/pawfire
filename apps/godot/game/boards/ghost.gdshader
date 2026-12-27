shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, fog_disabled, depth_draw_always;
// Where a piece could be put, for the player's own eyes: see game/boards/piece.gdshaderinc
#define GHOST
#define ONE_ROUND
#include "res://game/boards/piece.gdshaderinc"
