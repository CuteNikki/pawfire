/**
 * Whether Godot makes a program and then never draws with it. For every shader of the world it makes four at once, for things with light
 * maps next to all kinds of lights, and only later those it really draws with. BASE_PASS is only for pictures with colors, and there it
 * says DISABLE_LIGHTMAP for whatever has no light map, which is everything in the game (drivers/gles3/rasterizer_scene_gles3.cpp).
 */
export function isNeverDrawn(shader: string) {
  if (!/^#define BASE_PASS\s*$/m.test(shader)) return false;
  return /^#define MODE_RENDER_DEPTH\s*$/m.test(shader) || !/^#define DISABLE_LIGHTMAP\s*$/m.test(shader);
}
