import * as THREE from 'three';

import { sharedTime } from './shared-time';

/**
 * Curtains of light that run over the camp from one horizon to the other, in metres: how far to the side of the
 * camera each hangs, how high above it, how tall it is, and how bright.
 */
const CURTAINS = [
  { side: -640, low: 112, tall: 210, seed: 0, light: 0.8 },
  { side: -270, low: 104, tall: 165, seed: 4.7, light: 0.85 },
  { side: -60, low: 118, tall: 150, seed: 9.1, light: 0.6 },
  { side: 190, low: 122, tall: 170, seed: 14.3, light: 0.5 },
] as const;
/** How far they go to either side, in metres. */
const REACH = 1900;
const PIECES = { along: 420, up: 12 };
/** This much of a curtain is the glow below its edge. */
const BELOW = 0.16;
/** How quickly it comes and goes, as a share of the rest of the way per second. */
const EASE = 0.5;
/** Screens show faint light much brighter than it is, so it comes and goes evenly for how bright it looks. */
const GAMMA = 2.2;
/** Less than this, of how bright it looks, can't be seen. */
const FAINT = 0.002;

const uniforms = { auroraTime: { value: 0 }, auroraStrength: { value: 0 } };

/** What the curtains look like, for the sky and for the water below. */
const CURTAIN = `
  uniform float auroraTime;
  uniform float auroraStrength;

  /** Whole numbers, as fractions get rounded differently on both sides of a cell, which shows as a hard line. */
  float auroraHash(int n) {
    uint any = uint(n) * 1597334677u;
    any = (any ^ (any >> 15)) * 3812015801u;
    return float(any >> 8) / 16777216.0;
  }
  float auroraNoise(float at) {
    float f = fract(at);
    int cell = int(floor(at));
    return mix(auroraHash(cell), auroraHash(cell + 1), f * f * (3.0 - 2.0 * f));
  }
  /** How far to the side its folds take it. */
  float auroraFold(float x, float seed) {
    float t = auroraTime * 0.1;
    return sin(x * 0.0058 + seed + t * 0.5) * 58.0 + sin(x * 0.0171 + seed * 2.0 - t * 0.8) * 12.0
      + sin(x * 0.047 + seed + t * 1.3) * 2.0;
  }
  /** Its light at a spot along it, in metres, and from 0 at its lower edge to 1 at the top. Rays finer than \`blur\` run together. */
  vec3 auroraCurtain(float x, float up, float seed, float blur) {
    // Nothing of it is left above its top, that far below its edge, and past its ends
    if (up > 1.0 || up < -0.6 || abs(x) > ${REACH.toFixed(1)}) return vec3(0.0);
    float t = auroraTime;
    float shift = seed * 37.0 + 5000.0;
    float fine = blur >= 4.0 ? 0.5 : mix(auroraNoise((x + shift) * 0.24 + t * 0.35), 0.5, smoothstep(1.0, 4.0, blur));
    float rays = mix(auroraNoise((x + shift) * 0.075 - t * 0.12), 0.5, smoothstep(4.0, 14.0, blur));
    // Parts of it light up while others fade, and now and then a wave of light runs along
    float parts = smoothstep(0.22, 0.75, auroraNoise((x + shift) * 0.0042 - t * 0.035));
    float wave = pow(auroraNoise((x + shift) * 0.011 + t * 0.3), 3.0);
    // Each ray ends at its own height
    float height = up / (0.45 + rays * 0.55);
    float body = pow(max(0.0, 1.0 - height), 1.7) * smoothstep(0.0, 0.05, up);
    float edge = exp(-abs(up - 0.045) * 26.0);
    float halo = exp(-abs(up) * 9.0) * 0.16;

    // Green at the bottom, over teal to violet, and rose in some places
    float rose = smoothstep(0.35, 0.7, auroraNoise((x + shift) * 0.0031 + t * 0.02 + 40.0));
    vec3 high = mix(vec3(0.30, 0.16, 0.95), vec3(0.95, 0.18, 0.62), rose);
    vec3 color = mix(vec3(0.06, 0.95, 0.16), vec3(0.03, 0.62, 0.45), smoothstep(0.1, 0.4, height));
    color = mix(color, high, smoothstep(0.25, 0.75, height));
    vec3 light = color * body * (0.35 + rays * 0.45 + fine * 0.4);
    light += mix(vec3(0.38, 1.0, 0.36), vec3(1.0, 0.42, 0.62), min(1.0, wave * 2.0) * rose) * edge * (0.25 + fine * 0.35);
    light += vec3(0.05, 0.75, 0.25) * halo;
    return light * (0.12 + parts * 0.88) * (0.8 + wave * 1.3) * (1.0 - smoothstep(${(REACH * 0.55).toFixed(1)}, ${REACH.toFixed(1)}, abs(x)));
  }`;

/** For shaders that have the aurora in a mirror: its light from the way they look, by where that meets each curtain. */
export const AURORA_MIRROR = {
  uniforms,
  pars: `${CURTAIN}
  vec3 auroraFrom(vec3 look) {
    vec3 light = vec3(0.0);
    float away;
    float x;
    ${CURTAINS.map(({ side, low, tall, seed, light }) => {
      const [at, start, height] = [side, low, tall].map((metres) => metres.toFixed(1));
      return `
    if (look.z * ${at} > 0.0) {
      away = ${at} / look.z;
      x = away * look.x;
      away = max(0.0, (${at} + auroraFold(x, ${seed.toFixed(1)})) / look.z);
      light += auroraCurtain(away * look.x, (away * look.y - ${start}) / ${height}, ${seed.toFixed(1)}, 8.0) * ${light.toFixed(2)};
    }`;
    }).join('')}
    return light * auroraStrength;
  }`,
};

/** Northern lights, all across the sky in some nights. */
export class Aurora {
  readonly root = new THREE.Group();
  /** How bright it looks, from 0 to 1. */
  private looks = 0;

  constructor() {
    for (const curtain of CURTAINS) this.root.add(makeCurtain(curtain));
    uniforms.auroraStrength.value = 0;
    this.root.visible = false;
  }

  /** From 0 for none to 1. */
  get strength() {
    return uniforms.auroraStrength.value;
  }

  /** `strength` is what it should get to. */
  update(strength: number, seconds: number) {
    this.looks += (strength ** (1 / GAMMA) - this.looks) * (1 - Math.exp(-EASE * seconds));
    this.root.visible = this.looks > FAINT;
    uniforms.auroraStrength.value = this.root.visible ? this.looks ** GAMMA : 0;
    uniforms.auroraTime.value = sharedTime.slow;
  }
}

function makeCurtain({ side, low, tall, seed, light }: (typeof CURTAINS)[number]) {
  // Its corners are how far along and how far up they are. The shader hangs it up.
  const geometry = new THREE.PlaneGeometry(2, 1, PIECES.along, PIECES.up).translate(0, 0.5, 0);
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending,
    uniforms: {
      ...uniforms,
      side: { value: side },
      low: { value: low },
      tall: { value: tall },
      seed: { value: seed },
      light: { value: light },
    },
    vertexShader: `
      ${CURTAIN}
      uniform float side;
      uniform float low;
      uniform float tall;
      uniform float seed;
      varying vec2 spot;
      varying vec2 across;
      varying vec2 towards;
      /** Folds that swing back over themselves, as cloth does. */
      vec2 hang(float x, float up) {
        float t = auroraTime * 0.1;
        return vec2(x + sin(x * 0.021 + seed + t) * 9.0, side + auroraFold(x, seed) + up * sin(x * 0.012 - t + seed) * 14.0);
      }
      void main() {
        // Finer in the middle, which is closest
        float x = mix(position.x, position.x * position.x * position.x, 0.7) * ${REACH.toFixed(1)};
        float up = mix(${(-BELOW).toFixed(2)}, 1.0, position.y);
        spot = vec2(x, up);
        float height = low + sin(x * 0.0043 + seed + auroraTime * 0.07) * 12.0 + up * tall;
        vec2 at = hang(x, up);
        vec2 along = hang(x + 1.0, up) - at;
        across = vec2(-along.y, along.x);
        // It hangs around the camera
        towards = at;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(at.x, height, at.y, 1.0);
        // Behind everything, however far away that is
        gl_Position.z = gl_Position.w * 0.99999;
      }`,
    fragmentShader: `
      ${CURTAIN}
      uniform float seed;
      uniform float light;
      varying vec2 spot;
      varying vec2 across;
      varying vec2 towards;
      void main() {
        vec3 color = auroraCurtain(spot.x, spot.y, seed, fwidth(spot.x)) * light * auroraStrength;
        // Out at the very bottom, below the glow
        color *= smoothstep(${(-BELOW).toFixed(2)}, 0.0, spot.y);
        // Fainter where it turns away, for softer folds
        color *= mix(0.4, 1.0, smoothstep(0.0, 0.5, abs(dot(normalize(across), normalize(towards)))));
        gl_FragColor = vec4(color, 1.0);
        #include <colorspace_fragment>
      }`,
  });
  const mesh = new THREE.Mesh(geometry, material);
  mesh.frustumCulled = false;
  return mesh;
}
