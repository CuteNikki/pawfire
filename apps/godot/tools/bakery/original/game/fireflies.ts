import * as THREE from 'three';

import { between, createRandom, isUnderRoof } from '@campfire/shared';

import { land } from './here';
import { fogUniforms, LOST_IN_FOG } from './in-fog';
import type { Spot } from './scatter';

const COUNT = 110;
/** How far from a flower they are, and how high up, in metres. */
const AROUND = 2.2;
const HEIGHT = [0.35, 1.7] as const;
/** How far they drift at most, in metres, and how often they look for a spot that keeps them out of tents. */
const DRIFTS = 1.1;
const TRIES = 12;
/** How big their glow is, in metres. */
const SIZE = 0.2;
/** How fast one that had to go around someone gets back on its way, by the second. */
const RETURNS = 1.2;

/** Little lights that drift over the meadows at night, each blinking in its own time. */
export class Fireflies {
  readonly points: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;
  private flies: { home: THREE.Vector3; beat: number; at: THREE.Vector3; aside: THREE.Vector3 }[] = [];
  private places: THREE.BufferAttribute;
  private way = new THREE.Vector3();

  constructor(flowers: readonly Spot[]) {
    const random = createRandom(77);
    const beats: number[] = [];
    for (let i = 0; i < COUNT; i++) {
      const { x, y, z } = flowers[Math.floor(random() * flowers.length)] ?? { x: 0, y: 0, z: 0 };
      const near = () => [x + between(random, -AROUND, AROUND), z + between(random, -AROUND, AROUND)] as const;
      let [nearX, nearZ] = near();
      for (let k = 0; k < TRIES && isUnderRoof(land, nearX, nearZ, DRIFTS); k++) [nearX, nearZ] = near();
      const home = new THREE.Vector3(nearX, y + between(random, ...HEIGHT), nearZ);
      const beat = random() * 100;
      beats.push(beat);
      this.flies.push({ home, beat, at: home.clone(), aside: new THREE.Vector3() });
    }
    const geometry = new THREE.BufferGeometry();
    this.places = new THREE.BufferAttribute(new Float32Array(COUNT * 3), 3).setUsage(THREE.DynamicDrawUsage);
    geometry.setAttribute('position', this.places);
    geometry.setAttribute('beat', new THREE.Float32BufferAttribute(beats, 1));
    const material = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      fog: true,
      uniforms: { ...fogUniforms(), time: { value: 0 }, dark: { value: 0 }, pixels: { value: 1 } },
      vertexShader: `
        attribute float beat;
        uniform float time;
        uniform float dark;
        uniform float pixels;
        varying float glow;
        #include <fog_pars_vertex>
        void main() {
          vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
          // Lights up slowly, and is out for a while in between
          glow = smoothstep(0.1, 0.9, sin(time * 1.1 + beat * 7.0)) * dark;
          gl_Position = projectionMatrix * mvPosition;
          gl_PointSize = pixels * ${SIZE.toFixed(2)} * projectionMatrix[1][1] / max(0.3, -mvPosition.z);
          #include <fog_vertex>
        }`,
      fragmentShader: `
        varying float glow;
        #include <fog_pars_fragment>
        void main() {
          float away = length(gl_PointCoord - 0.5) * 2.0;
          float light = smoothstep(0.24, 0.12, away) + pow(max(0.0, 1.0 - away), 2.2) * 0.45;
          gl_FragColor = vec4(vec3(0.95, 1.0, 0.45) * light * glow, 1.0);
          #include <colorspace_fragment>
          ${LOST_IN_FOG}
        }`,
    });
    this.points = new THREE.Points(geometry, material);
    this.points.frustumCulled = false;
    this.points.visible = false;
  }

  /** `height` is how many pixels high the picture is, and `goAround` keeps a spot out of everyone. */
  update(time: number, seconds: number, dark: number, height: number, goAround: (at: THREE.Vector3) => void) {
    const { uniforms } = this.points.material;
    // They come out once it's nearly night
    const out = THREE.MathUtils.smoothstep(dark, 0.5, 0.95);
    this.points.visible = out > 0;
    for (const [name, value] of Object.entries({ time, dark: out, pixels: height / 2 })) {
      const uniform = uniforms[name];
      if (uniform) uniform.value = value;
    }
    if (!this.points.visible) return;
    const { places, way } = this;
    const { sin, cos } = Math;
    const back = Math.exp(-RETURNS * seconds);
    this.flies.forEach(({ home, beat, at, aside }, i) => {
      const t = time * 0.35 + beat;
      way
        .set(sin(t) + sin(t * 1.7), sin(t * 1.3) * 0.45, cos(t * 0.9) + cos(t * 2.1))
        .multiplyScalar(0.55)
        .add(home);
      at.copy(way).add(aside.multiplyScalar(back));
      goAround(at);
      aside.subVectors(at, way);
      places.setXYZ(i, at.x, at.y, at.z);
    });
    places.needsUpdate = true;
  }

  dispose() {
    this.points.geometry.dispose();
    this.points.material.dispose();
  }
}
