import { AURORA_MIRROR } from './aurora';

/** What the sea and other waters are drawn with, for all of them to look alike. */
export const WATER_PARTS = {
  colors: { shallow: '#7fdccb', deep: '#2f8fae', foam: '#f7fffb' },
  pars: `
  ${AURORA_MIRROR.pars}

  // Made of nothing but fractions, as a sine isn't the same on both sides of a cell
  float hash(vec2 p) {
    vec3 any = fract(p.xyx * 0.1031);
    any += dot(any, any.yzx + 33.33);
    return fract((any.x + any.y) * any.z);
  }
  float noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(
      mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
      mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
  }

  /** It's only as blue as the sky. */
  vec3 underClouds(vec3 color, float overcast) {
    return mix(color, dot(color, vec3(0.25, 0.55, 0.2)) * vec3(0.8, 1.0, 1.12), overcast * 0.6);
  }

  /** Northern lights in the water. Waves pull them apart, up and down more than to the sides. */
  vec3 auroraIn(vec3 spot, float time) {
    if (auroraStrength <= 0.0) return vec3(0.0);
    vec3 look = normalize(spot - cameraPosition);
    vec2 tilt = vec2(noise(spot.xz * vec2(0.6, 1.9) + time * 0.5), noise(spot.xz * vec2(0.5, 2.6) - time * 0.4)) - 0.5;
    vec3 mirrored = vec3(look.x + tilt.x * 0.12, abs(look.y) + 0.12 + tilt.y * 0.34, look.z);
    return auroraFrom(mirrored) * 0.5 * (1.0 - smoothstep(0.1, 0.9, abs(look.y)) * 0.7);
  }`,
};
