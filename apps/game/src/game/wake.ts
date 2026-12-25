import * as THREE from 'three';

import { Daylight } from './daylight';

/** How long the water stays stirred up behind someone, in seconds. */
const LIFE = 2.4;
/** How far apart the points along a wake are, in metres, and how many there can be. */
const STEP = 0.08;
const POINTS = 160;
/** Half as wide as a wake is around whoever makes it, and how much that grows in a second, in metres. */
const WIDTH = 0.27;
const SPREAD = 0.24;
/** The front of a wake, going around whoever makes it: how far ahead, and how wide there, up to 1. */
const BOW = [
  [0.29, 0],
  [0.27, 0.35],
  [0.2, 0.68],
  [0.1, 0.9],
  [0, 1],
] as const;
/** How many points to both sides of one tell which way the trail goes there, for round corners. */
const ROUND = 4;

interface Point {
  x: number;
  z: number;
  age: number;
  strength: number;
  /** How far along the trail it is, in metres. */
  along: number;
}

/** Half as wide as the trail is at a point. */
const width = ({ age }: Point) => WIDTH + SPREAD * age;

export function makeWakeMaterial() {
  return new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    fog: true,
    uniforms: {
      ...THREE.UniformsUtils.clone(THREE.UniformsLib.fog),
      foam: { value: new THREE.Color('#f7fffb') },
      daylight: Daylight.tint,
    },
    vertexShader: `
      // From one side to the other in metres, half the width, how old it is up to 1, and how strong
      attribute vec4 wake;
      attribute float along;
      varying vec4 at;
      varying float far;
      #include <fog_pars_vertex>
      void main() {
        at = wake;
        far = along;
        vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
        gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }`,
    fragmentShader: `
      uniform vec3 foam;
      uniform vec3 daylight;
      varying vec4 at;
      varying float far;
      #include <common>
      #include <fog_pars_fragment>
      void main() {
        float left = 1.0 - at.z;
        float inside = at.y - abs(at.x);
        float soft = fwidth(inside);
        // Lines along both sides that get thinner and break up, each in its own places
        float uneven = sin(far * 5.0 + sign(at.x)) * 0.5 + sin(far * 8.3 - sign(at.x) * 2.0) * 0.5;
        float thick = max(0.0, 0.075 * left + 0.03 * uneven * smoothstep(1.0, 0.6, left) - 0.012 * at.z);
        float line = 1.0 - smoothstep(thick - soft, thick + soft, inside);
        // And softer ones that follow further in
        float follows = at.y * 0.42;
        float thin = max(0.0, 0.028 * (left - 0.25) * smoothstep(0.0, 0.1, at.z) + 0.02 * (uneven - 0.4) * at.z);
        float inner = 1.0 - smoothstep(thin, thin + soft * 2.0, abs(inside - follows));
        float alpha = max(line * 0.9, inner * 0.45 * step(0.001, thin)) * smoothstep(0.0, 0.4, left) * at.w;
        gl_FragColor = vec4(foam * daylight, alpha);
        #include <colorspace_fragment>
        #include <fog_fragment>
      }`,
  });
}

/** The trail of someone who moves through the water: a line on both sides that spreads out behind them. */
export class Wake {
  readonly mesh: THREE.Mesh;
  private points: Point[] = [];
  private places = new Float32Array((POINTS + BOW.length) * 2 * 3);
  private wake = new Float32Array((POINTS + BOW.length) * 2 * 4);
  private along = new Float32Array((POINTS + BOW.length) * 2);
  private geometry = new THREE.BufferGeometry();
  private way = new THREE.Vector2();
  private strength = 0;

  constructor(material: THREE.Material, height: number) {
    for (let i = 1; i < this.places.length; i += 3) this.places[i] = height;
    this.geometry.setAttribute('position', new THREE.BufferAttribute(this.places, 3).setUsage(THREE.DynamicDrawUsage));
    this.geometry.setAttribute('wake', new THREE.BufferAttribute(this.wake, 4).setUsage(THREE.DynamicDrawUsage));
    this.geometry.setAttribute('along', new THREE.BufferAttribute(this.along, 1).setUsage(THREE.DynamicDrawUsage));
    const sides: number[] = [];
    for (let i = 0; i < POINTS + BOW.length - 1; i++) {
      const [a, b, c, d] = [i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 3];
      sides.push(a, b, c, b, d, c);
    }
    this.geometry.setIndex(sides);
    this.mesh = new THREE.Mesh(this.geometry, material);
    this.mesh.frustumCulled = false;
    // After the sea, which it lies on
    this.mesh.renderOrder = 1;
  }

  get isGone() {
    return this.points.length === 0;
  }

  /** Whoever makes it is at this spot now. `moving` is false once they stop. */
  follow(x: number, z: number, moving: boolean, seconds: number) {
    this.strength += (Number(moving) - this.strength) * (1 - Math.exp(-7 * seconds));
    const last = this.points.at(-1);
    const [dx, dz] = last ? [x - last.x, z - last.z] : [0, 0];
    const far = Math.hypot(dx, dz);
    if (last && far < STEP) return;
    if (far > 0) this.way.set(dx / far, dz / far);
    this.points.push({ x, z, age: 0, strength: this.strength, along: (last?.along ?? 0) + far });
    if (this.points.length > POINTS) this.points.shift();
  }

  /** Lets it spread and fade. It goes on up to `head`, for as long as someone makes it. */
  update(seconds: number, head: { x: number; z: number } | null) {
    for (const point of this.points) point.age += seconds;
    while (this.points[0] && this.points[0].age > LIFE) this.points.shift();

    let count = 0;
    const { x: wayX, y: wayZ } = this.way;
    const put = (x: number, z: number, wayX: number, wayZ: number, half: number, point: Omit<Point, 'x' | 'z'>) => {
      for (const side of [-1, 1]) {
        const [atX, atZ] = [x - wayZ * half * side, z + wayX * half * side];
        this.places[count * 3] = atX;
        this.places[count * 3 + 2] = atZ;
        // In a bend, the inner side would cross the rest of the trail
        const crosses = this.points.some((other) => Math.hypot(other.x - atX, other.z - atZ) < width(other) * 0.94);
        this.wake.set([half * side, half, point.age / LIFE, crosses ? 0 : point.strength], count * 4);
        this.along[count] = point.along;
        count++;
      }
    };
    this.points.forEach((point, i) => {
      const before = this.points[Math.max(0, i - ROUND)] ?? point;
      const after = this.points[i + ROUND] ?? head ?? this.points.at(-1) ?? point;
      const [dx, dz] = [after.x - before.x, after.z - before.z];
      const far = Math.hypot(dx, dz);
      if (far > 0.001) put(point.x, point.z, dx / far, dz / far, width(point), point);
      else put(point.x, point.z, wayX, wayZ, width(point), point);
    });
    const last = this.points.at(-1);
    if (head && last) {
      const front = { age: 0, strength: this.strength, along: last.along };
      for (const [ahead, wide] of [...BOW].reverse())
        put(head.x + wayX * ahead, head.z + wayZ * ahead, wayX, wayZ, WIDTH * wide, front);
    }
    this.geometry.setDrawRange(0, Math.max(0, count / 2 - 1) * 6);
    for (const name of ['position', 'wake', 'along']) this.geometry.getAttribute(name).needsUpdate = true;
  }

  dispose() {
    this.mesh.removeFromParent();
    this.geometry.dispose();
  }
}
