// Whoever is right in front of the camera fades, in ever fewer dots like trees do: `LEAVE_OUT` in `fragment()`. Shadows stay.
// Leaving out dots costs a lot on phones, so only those who fade have paint with `CLEAR`: see `Figure.fade`.
#ifdef CLEAR
#include "res://game/island/dots.gdshaderinc"
// How much is gone, from 0 to 1
uniform float left_out;
#define LEAVE_OUT if (!IN_SHADOW_PASS && left_out > dots_at(FRAGCOORD.xy)) discard
#else
#define LEAVE_OUT
#endif
