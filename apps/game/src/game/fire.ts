import * as THREE from 'three';

import { tinted } from './daylight';
import { fogUniforms, LOST_IN_FOG } from './in-fog';
import { Quiet } from './quiet';
import type { Vector } from './sculpt';

/** How wide and how high the picture of the flames is, in metres, with some room for them to flicker. */
const SIZE = { width: 1.3, height: 1.3 };
/** How far in front of their middle they are drawn, for them to lick at the wood on this side too. */
const AHEAD = 0.24;

/**
 * Flames about a metre high, drawn on a sheet that always faces the camera: tongues that rise, get narrower and come
 * off, in bands from orange on the outside to pale yellow at the core.
 */
export class Flames {
  readonly root = new THREE.Group();
  private sheet: THREE.Mesh<THREE.BufferGeometry, THREE.ShaderMaterial>;

  constructor() {
    const geometry = new THREE.PlaneGeometry(SIZE.width, SIZE.height).translate(0, SIZE.height / 2, 0);
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      fog: true,
      uniforms: { ...fogUniforms(), time: { value: 0 } },
      vertexShader: `
        varying vec2 spot;
        #include <fog_pars_vertex>
        void main() {
          spot = vec2(position.x / ${(SIZE.width / 2).toFixed(3)}, position.y / ${SIZE.height.toFixed(3)});
          vec3 middle = modelMatrix[3].xyz;
          vec3 up = modelMatrix[1].xyz;
          float size = length(up);
          up /= size;
          vec3 look = normalize(cameraPosition - middle);
          middle += look * size * ${AHEAD.toFixed(2)};
          // Seen from above it leans back, or there'd be next to nothing of it
          up = normalize(up - look * dot(up, look) * 0.6);
          vec3 right = normalize(cross(up, look));
          vec4 mvPosition = viewMatrix * vec4(middle + (right * position.x + up * position.y) * size, 1.0);
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }`,
      fragmentShader: `
        uniform float time;
        varying vec2 spot;
        #include <fog_pars_fragment>
        float hash(vec2 p) {
          vec3 at = fract(p.xyx * 0.1031);
          at += dot(at, at.yzx + 33.33);
          return fract((at.x + at.y) * at.z);
        }
        float noise(vec2 p) {
          vec2 cell = floor(p);
          vec2 f = fract(p);
          f = f * f * (3.0 - 2.0 * f);
          return mix(
            mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
            mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
        }
        /** How far inside a flame of some size this is, below 0 outside of it. */
        float flame(float size, float speed) {
          vec2 at = vec2(spot.x, spot.y / size);
          float up = clamp(at.y, 0.0, 1.0);
          float rising = noise(vec2(at.x * 2.4 + 7.0, at.y * 2.6 - time * speed)) - 0.5;
          float fine = noise(vec2(at.x * 5.5, at.y * 5.0 - time * speed * 1.7)) - 0.5;
          // It sways more the higher up it is
          float x = at.x / size + (rising * 0.75 + fine * 0.45) * up + sin(time * 1.9 + at.y * 3.0) * 0.07 * up;
          // Round at the bottom, widest low down, and pointed at the top
          float wide = 0.58 * sqrt(smoothstep(0.01, 0.2, at.y)) * pow(max(0.0, 1.0 - up), 0.85);
          // Tongues of different heights next to each other
          wide += (noise(vec2(at.x * 4.0 + 3.0, at.y * 1.6 - time * speed * 0.9)) - 0.5) * 0.42 * smoothstep(0.1, 0.55, up) * (1.0 - up * 0.6);
          // Nothing at all past its ends
          return wide - abs(x) - smoothstep(0.85, 1.0, at.y) * 0.5 - (1.0 - smoothstep(0.0, 0.03, at.y)) * 0.3;
        }
        float inside(float value) {
          float soft = max(fwidth(value), 1e-4);
          return smoothstep(-soft, soft, value);
        }
        void main() {
          float outer = inside(flame(0.95, 1.5));
          if (outer <= 0.0) discard;
          vec3 color = mix(vec3(0.91, 0.32, 0.12), vec3(0.98, 0.5, 0.16), smoothstep(0.75, 0.1, spot.y));
          color = mix(color, vec3(1.0, 0.67, 0.22), inside(flame(0.72, 1.35)));
          color = mix(color, vec3(1.0, 0.86, 0.42), inside(flame(0.5, 1.2)));
          color = mix(color, vec3(1.0, 0.97, 0.78), inside(flame(0.3, 1.05)));
          gl_FragColor = vec4(color, outer * 0.95);
          ${LOST_IN_FOG}
        }`,
    });
    this.sheet = new THREE.Mesh(geometry, material);
    // It's drawn elsewhere than its corners say
    this.sheet.frustumCulled = false;
    this.sheet.renderOrder = 1;
    this.root.add(this.sheet);
  }

  update(time: number) {
    this.sheet.material.uniforms.time!.value = time;
  }

  dispose() {
    this.root.removeFromParent();
    this.sheet.geometry.dispose();
    this.sheet.material.dispose();
  }
}

/** How long a tail burns, and how long it smokes after that, in seconds. */
export const BURN_SECONDS = 3.4;
/** How long the wagging tail takes to put it out, at the end of that. */
const FADE_SECONDS = 1.3;
const SMOKE_SECONDS = 1.3;
const FLAME_SIZE = 0.42;
/** How much a flame points up, rather than along the tail. */
const UPRIGHT = 0.85;
const PUFFS = 5;

/** What a cat gets from sitting down in a campfire: a little fire on the tip of its tail, and then smoke. */
export class TailFire {
  readonly root = new Quiet();
  private flames = new Flames();
  private puffs: THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>[];
  private smoke = new THREE.SphereGeometry(0.05, 8, 6);
  private way = new THREE.Quaternion();
  /** Seconds since it last touched the fire. */
  private age = Infinity;

  constructor() {
    this.puffs = Array.from({ length: PUFFS }, () => {
      const material = tinted(new THREE.MeshBasicMaterial({ color: '#77707c', transparent: true, depthWrite: false }));
      return new THREE.Mesh(this.smoke, material);
    });
    this.root.add(this.flames.root, ...this.puffs);
    this.root.visible = false;
  }

  /** Puts it on a tail, on the bone and at the spot where that one ends. */
  moveTo(bone: THREE.Object3D, spot: Vector) {
    bone.add(this.root);
    this.root.position.set(...spot);
  }

  get burning() {
    return this.age < BURN_SECONDS;
  }

  light() {
    this.age = 0;
  }

  update(time: number, seconds: number) {
    this.age += seconds;
    const smoking = this.age - BURN_SECONDS;
    this.root.visible = smoking < SMOKE_SECONDS;
    if (!this.root.visible) return;
    // Whichever way the tail points, fire and smoke go up
    this.root.quaternion.identity();
    if (this.root.parent) {
      this.root.quaternion.slerp(this.root.parent.getWorldQuaternion(this.way).invert(), UPRIGHT);
    }
    // Smaller bit by bit, flaring up again in between
    const fading = THREE.MathUtils.smoothstep(-smoking, 0, FADE_SECONDS);
    const size = fading * (1 - Math.sin(this.age * 11) * 0.3 * (1 - fading)) * FLAME_SIZE;
    this.flames.root.visible = size > 0;
    this.flames.root.scale.setScalar(Math.max(size, 0.001));
    this.flames.update(time * 1.7);
    this.puffs.forEach((puff, i) => {
      const age = (smoking + 0.2 - i * 0.14) / (SMOKE_SECONDS - 0.4);
      puff.visible = age > 0 && age < 1;
      puff.position.set(Math.sin(i * 2.1 + age * 3) * 0.05, 0.06 + age * 0.55, Math.cos(i * 2.6) * 0.03);
      puff.scale.setScalar(0.7 + age * 1.2);
      puff.material.opacity = 0.75 * (1 - age);
    });
  }

  dispose() {
    this.flames.dispose();
    this.smoke.dispose();
    for (const { material } of this.puffs) material.dispose();
  }
}
