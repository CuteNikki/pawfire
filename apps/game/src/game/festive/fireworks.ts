import * as THREE from 'three';

import { between, createRandom } from '@campfire/shared';

import { isAmongLeftOut } from '../chosen';
import { fogUniforms, LOST_IN_FOG } from '../in-fog';
import type { Moment, Moving } from './parts';

const { cos, exp, floor, max, min, PI, sin, sqrt } = Math;

/** A rocket may go up this often, in ms, how likely it does, and how long one lasts at most until nothing is left of it. */
const EVERY = 520;
const CHANCE = 0.8;
const LASTS = 5000;
/** How many of them can be in the air at once. */
const MOST = Math.ceil(LASTS / EVERY);
/**
 * How far from the campfire they burst, how high up, and how far their sparks fly, in metres: right above the trees, where
 * someone who looks at their character sees them.
 */
const AWAY = [80, 130] as const;
const HIGH = [25, 42] as const;
const REACH = [12, 20] as const;
/** How long one takes to get up there, and how long its sparks glow, in seconds. */
const RISE = 1.35;
const GLOW = [1.7, 2.6] as const;
const SPARKS = 110;
/** Each spark is followed by where it was a moment ago, for a tail. */
const TAIL = 4;
const BEHIND = 0.055;
/** How fast the air stops them, and how fast they fall. */
const DRAG = 2.3;
const FALL = 2.6;
const COLORS = ['#ffae2b', '#ff3d5c', '#3d9dff', '#56dd62', '#b35cff', '#ffdc9c'] as const;

type Kind = 'ball' | 'double' | 'ring' | 'heart';
const KINDS: readonly Kind[] = ['ball', 'ball', 'double', 'double', 'ring', 'heart'];

interface Rocket {
  /** When it goes up, on the server's clock in ms. */
  at: number;
  spot: THREE.Vector3;
  glow: number;
  sparks: { way: THREE.Vector3; color: THREE.Color; beat: number }[];
}

/** Which way each spark flies, and how fast next to the fastest. `right` is to the right for whoever is at the camp. */
function wayOf(kind: Kind, i: number, random: () => number, right: THREE.Vector3) {
  const share = i / SPARKS;
  const up = new THREE.Vector3(0, 1, 0);
  if (kind === 'heart') {
    const turn = share * PI * 2;
    const [x, y] = [sin(turn) ** 3, (13 * cos(turn) - 5 * cos(2 * turn) - 2 * cos(3 * turn) - cos(4 * turn)) / 16];
    return right.clone().multiplyScalar(x).addScaledVector(up, y);
  }
  if (kind === 'ring' && i % 3) {
    const turn = share * PI * 2;
    return right
      .clone()
      .multiplyScalar(cos(turn))
      .addScaledVector(up, sin(turn) * 0.45)
      .addScaledVector(right.clone().cross(up), sin(turn) * 0.9);
  }
  // Evenly in all directions
  const y = 1 - 2 * ((i + 0.5) / SPARKS);
  const turn = i * PI * (3 - sqrt(5));
  const flat = sqrt(1 - y * y);
  const inner = kind === 'ring' || (kind === 'double' && i % 3 === 0) ? 0.45 : between(random, 0.9, 1);
  return new THREE.Vector3(cos(turn) * flat, y, sin(turn) * flat).multiplyScalar(inner);
}

/** The rocket of a turn, or none. */
function rocketOf(turn: number): Rocket | null {
  const random = createRandom(Math.imul(turn, 0x9e3779b9));
  if (random() > CHANCE) return null;
  const way = random() * PI * 2;
  const away = between(random, ...AWAY);
  const pick = <Item>(items: readonly Item[]) => items[floor(random() * items.length)] as Item;
  const kind = pick(KINDS);
  const [color, other] = [new THREE.Color(kind === 'heart' ? COLORS[1] : pick(COLORS)), new THREE.Color(pick(COLORS))];
  const right = new THREE.Vector3(-cos(way), 0, sin(way));
  const reach = between(random, ...REACH) * (kind === 'heart' ? 0.8 : 1);
  return {
    at: turn * EVERY + random() * EVERY * 0.6,
    spot: new THREE.Vector3(sin(way) * away, between(random, ...HIGH), cos(way) * away),
    glow: between(random, ...GLOW),
    sparks: Array.from({ length: SPARKS }, (_, i) => ({
      way: wayOf(kind, i, random, right).multiplyScalar(reach),
      color: (kind === 'double' || kind === 'ring') && i % 3 === 0 ? other : color,
      beat: random() * PI * 2,
    })),
  };
}

/** Rockets that go up all around the island once it gets dark, the same ones at the same time for everyone. */
export class Fireworks implements Moving {
  readonly is = 'particles';
  readonly root: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private rockets = new Map<number, Rocket | null>();
  private uniforms = { ...fogUniforms(), pixels: { value: 1 } };
  private places = new Float32Array(MOST * SPARKS * TAIL * 3);
  private colors = new Float32Array(MOST * SPARKS * TAIL * 3);
  private sizes = new Float32Array(MOST * SPARKS * TAIL);
  private count = 0;

  constructor() {
    const geometry = new THREE.BufferGeometry();
    for (const [name, values, size] of [
      ['position', this.places, 3],
      ['color', this.colors, 3],
      ['size', this.sizes, 1],
    ] as const)
      geometry.setAttribute(name, new THREE.BufferAttribute(values, size).setUsage(THREE.DynamicDrawUsage));
    this.root = new THREE.Points(
      geometry,
      new THREE.ShaderMaterial({
        transparent: true,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        vertexColors: true,
        fog: true,
        uniforms: this.uniforms,
        vertexShader: `
          attribute float size;
          uniform float pixels;
          varying vec3 glow;
          #include <fog_pars_vertex>
          void main() {
            vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
            glow = color;
            gl_Position = projectionMatrix * mvPosition;
            gl_PointSize = pixels * size * projectionMatrix[1][1] / max(0.3, -mvPosition.z);
            #include <fog_vertex>
          }`,
        fragmentShader: `
          varying vec3 glow;
          #include <fog_pars_fragment>
          void main() {
            float away = min(1.0, length(gl_PointCoord - 0.5) * 2.0);
            float core = 1.0 - smoothstep(0.12, 0.34, away);
            gl_FragColor = vec4(glow * (core * 0.9 + pow(1.0 - away, 2.6) * 0.6), 1.0);
            #include <colorspace_fragment>
            ${LOST_IN_FOG}
          }`,
      }),
    );
    this.root.frustumCulled = false;
    // After the sea and the clouds, which would be painted over them otherwise
    this.root.renderOrder = 1;
  }

  private add(x: number, y: number, z: number, { r, g, b }: THREE.Color, bright: number, size: number) {
    const { count } = this;
    if (count >= this.sizes.length || bright < 0.01) return;
    this.places.set([x, y, z], count * 3);
    this.colors.set([r * bright, g * bright, b * bright], count * 3);
    this.sizes[count] = size;
    this.count++;
  }

  private draw({ at, spot, glow, sparks }: Rocket, now: number, there: number) {
    const time = (now - at) / 1000;
    if (time < 0) return;
    if (time < RISE) {
      // Slower and slower the higher it gets
      for (let i = 0; i < 14; i++) {
        const part = max(0, (time - i * 0.012) / RISE);
        const high = 1 - (1 - part) ** 2;
        const sways = sin(part * 14 + at) * 0.35;
        this.add(spot.x + sways, spot.y * high, spot.z + sways, TRAIL, there * (1 - i / 14) * 0.6, 1.7 - i * 0.08);
      }
      return;
    }
    const since = time - RISE;
    if (since > glow) return;
    // One bright flash first
    this.add(spot.x, spot.y, spot.z, FLASH, there * max(0, 1 - since * 4) * 0.5, 12);
    for (const [k, { way, color, beat }] of sparks.entries()) {
      if (isAmongLeftOut(k)) continue;
      for (let i = 0; i < TAIL; i++) {
        const age = since - i * BEHIND;
        if (age < 0) break;
        const flown = 1 - exp(-DRAG * age);
        const left = 1 - age / glow;
        // They crackle at the end
        const flickers = left < 0.45 ? 0.55 + 0.45 * sin(now * 0.03 + beat * 9) : 1;
        this.add(
          spot.x + way.x * flown,
          spot.y + way.y * flown - (FALL * age * age) / 2,
          spot.z + way.z * flown,
          color,
          there * min(1, left * 1.8) * flickers * (i ? 0.4 * (1 - i / TAIL) : 1.15),
          2.5 * (0.55 + left * 0.45) * (1 - i * 0.13),
        );
      }
    }
  }

  update({ now, dark, height }: Moment) {
    const there = THREE.MathUtils.smoothstep(dark, 0.2, 0.6);
    this.root.visible = there > 0;
    if (!there) return;
    this.uniforms.pixels.value = height / 2;
    this.count = 0;
    const turn = floor(now / EVERY);
    for (const old of this.rockets.keys()) if (old <= turn - MOST || old > turn) this.rockets.delete(old);
    for (let one = turn - MOST + 1; one <= turn; one++) {
      let rocket = this.rockets.get(one);
      if (rocket === undefined) this.rockets.set(one, (rocket = rocketOf(one)));
      if (rocket) this.draw(rocket, now, there);
    }
    const { geometry } = this.root;
    geometry.setDrawRange(0, this.count);
    for (const name of ['position', 'color', 'size'] as const) geometry.getAttribute(name).needsUpdate = true;
  }

  dispose() {
    this.root.geometry.dispose();
    this.root.material.dispose();
  }
}

const TRAIL = new THREE.Color('#ffcf86');
const FLASH = new THREE.Color('#fff2d8');
