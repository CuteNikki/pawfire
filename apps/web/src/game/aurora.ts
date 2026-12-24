import * as THREE from 'three';

/** Curtains of light, one behind the other: how far away they hang, from where to where, and how bright they are. */
const CURTAINS = [
  { away: 300, low: 58, high: 150, middle: 0.15, width: 2.3, seed: 0, light: 0.7 },
  { away: 335, low: 95, high: 215, middle: -0.45, width: 1.9, seed: 4.7, light: 0.55 },
  { away: 360, low: 130, high: 250, middle: 0.75, width: 1.6, seed: 9.1, light: 0.4 },
] as const;
const PIECES = { along: 220, up: 10 };
/** How quickly it comes and goes, as a share of the rest of the way per second. */
const EASE = 0.5;

/** Northern lights, which drift over the far side of the sky from the moon in some nights. */
export class Aurora {
  readonly root = new THREE.Group();
  /** From 0 for none to 1. */
  strength = 0;
  private uniforms = { time: { value: 0 }, strength: { value: 0 } };

  constructor() {
    for (const curtain of CURTAINS) this.root.add(makeCurtain(curtain, this.uniforms));
    this.root.visible = false;
  }

  /** `strength` is what it should get to. */
  update(strength: number, seconds: number) {
    this.strength += (strength - this.strength) * (1 - Math.exp(-EASE * seconds));
    this.uniforms.time.value += seconds;
    this.uniforms.strength.value = this.strength;
    this.root.visible = this.strength > 0.005;
  }
}

function makeCurtain(
  { away, low, high, middle, width, seed, light }: (typeof CURTAINS)[number],
  shared: Aurora['uniforms'],
) {
  // Its corners are how far along and how far up they are. The shader hangs it up.
  const geometry = new THREE.PlaneGeometry(1, 1, PIECES.along, PIECES.up).translate(0.5, 0.5, 0);
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending,
    uniforms: {
      ...shared,
      away: { value: away },
      reach: { value: new THREE.Vector2(low, high) },
      middle: { value: middle },
      width: { value: width },
      seed: { value: seed },
      light: { value: light },
    },
    vertexShader: `
      uniform float time;
      uniform float away;
      uniform vec2 reach;
      uniform float middle;
      uniform float width;
      uniform float seed;
      varying vec2 spot;
      void main() {
        spot = position.xy;
        float t = time * 0.05 + seed;
        float along = spot.x * 9.0 + seed;
        // Folds that swing back over themselves, as cloth does
        float angle = middle + (spot.x - 0.5) * width + sin(along * 1.7 + t * 1.9) * 0.07 + sin(along * 3.9 - t * 2.6) * 0.03;
        float far = away + sin(along * 1.3 - t * 1.4) * 16.0 + sin(along * 3.1 + t * 2.1) * 7.0;
        float low = reach.x + sin(along * 0.8 + t * 1.6) * 14.0 + sin(along * 2.3 - t) * 5.0;
        float high = reach.y - reach.x + sin(along * 1.1 - t * 1.2) * 25.0;
        // It leans back a little on its way up
        far += spot.y * 14.0;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(sin(angle) * far, low + spot.y * high, -cos(angle) * far, 1.0);
        // Behind everything, however far away that is
        gl_Position.z = gl_Position.w * 0.99999;
      }`,
    fragmentShader: `
      uniform float time;
      uniform float strength;
      uniform float seed;
      uniform float light;
      varying vec2 spot;
      float hash(float n) { return fract(sin(n * 127.1 + seed * 3.7) * 43758.5453); }
      float noise(float at) {
        float f = fract(at);
        return mix(hash(floor(at)), hash(floor(at) + 1.0), f * f * (3.0 - 2.0 * f));
      }
      void main() {
        float t = time * 0.12;
        // Fine rays that shimmer, in wider patches that light up in turn
        float rays = 0.45 + noise(spot.x * 90.0 + t * 1.5) * 0.35 + noise(spot.x * 210.0 - t * 2.5) * 0.2;
        float patches = 0.3 + 0.7 * smoothstep(0.2, 0.75, noise(spot.x * 7.0 - t * 0.9));
        // Each ray ends at its own height
        float tall = 0.55 + noise(spot.x * 42.0 + t) * 0.45;
        float up = spot.y / tall;
        float glow = smoothstep(0.0, 0.09, spot.y) * pow(max(0.0, 1.0 - up), 1.5);
        float ends = smoothstep(0.0, 0.2, spot.x) * smoothstep(1.0, 0.8, spot.x);
        vec3 color = mix(vec3(0.05, 0.9, 0.2), vec3(0.04, 0.6, 0.4), smoothstep(0.15, 0.5, up));
        color = mix(color, vec3(0.5, 0.14, 0.65), smoothstep(0.35, 0.8, up));
        gl_FragColor = vec4(color * rays * patches * glow * ends * light * strength, 1.0);
        #include <colorspace_fragment>
      }`,
  });
  const mesh = new THREE.Mesh(geometry, material);
  mesh.frustumCulled = false;
  return mesh;
}
