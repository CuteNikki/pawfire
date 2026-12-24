import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom } from '@campfire/shared';
import type { Settings } from '@/settings';

import { disposeTree, SHADOW_DEPTH } from './toon';

const SHADOW_PIXELS = 2048;
const HORIZON = '#fde3bf';
const SUN_DIRECTION = new THREE.Vector3(0.55, 0.62, 0.52).normalize();

/** Light, air and everything in the distance. */
export class Sky {
  readonly root = new THREE.Group();
  readonly fog = new THREE.Fog(HORIZON, 45, 260);
  private sun = new THREE.DirectionalLight('#ffe6bf', 2.5);
  private dome: THREE.Mesh;
  private clouds: THREE.Group;
  private reach = 0;
  private detail = 1;

  constructor() {
    this.sun.castShadow = true;
    this.sun.shadow.mapSize.set(SHADOW_PIXELS, SHADOW_PIXELS);
    this.sun.shadow.bias = -0.00008;
    this.sun.shadow.camera.near = 1;
    this.sun.shadow.camera.far = 1 + SHADOW_DEPTH;

    this.dome = makeDome();
    this.clouds = makeClouds();
    this.root.add(this.sun, this.sun.target, new THREE.HemisphereLight('#cfe6f5', '#c9b48a', 1.65));
    this.root.add(this.dome, this.clouds, makeFarIslands());
  }

  setShadows(shadows: Settings['shadows']) {
    const { shadow } = this.sun;
    // Without any shadows at all, toon materials would take the sun for a lamp
    shadow.intensity = shadows === 'off' ? 0 : 1;
    shadow.autoUpdate = shadows !== 'off';
    this.detail = shadows === 'fine' ? 1 : 0.5;
    const size = SHADOW_PIXELS * this.detail;
    if (shadow.mapSize.x === size) return;
    shadow.mapSize.set(size, size);
    // Another one of the new size is made for the next frame
    shadow.map?.dispose();
    shadow.map = null;
    shadow.needsUpdate = true;
  }

  /** Sets how far from the player there are shadows, in metres. Closer in, they are finer. */
  setShadowReach(farthest: number) {
    // With fewer pixels to them, simple ones would be too coarse all the way
    const reach = farthest * (this.detail === 1 ? 1 : 0.7);
    if (reach === this.reach) return;
    this.reach = reach;
    const { camera } = this.sun.shadow;
    camera.left = camera.bottom = -reach;
    camera.right = camera.top = reach;
    camera.updateProjectionMatrix();
    // Coarser shadows need more distance from the surface they fall on, or they leave scratches on it
    this.sun.shadow.normalBias = (reach * 0.0028) / this.detail;
  }

  /** Keeps the shadows around the player and the sky around the camera. */
  update(seconds: number, player: THREE.Vector3, camera: THREE.Vector3) {
    // In whole steps, as shadows that slide along with every movement shimmer at their edges
    const grid = (this.reach * 2) / 64;
    const { target } = this.sun;
    target.position.set(Math.round(player.x / grid) * grid, 0, Math.round(player.z / grid) * grid);
    this.sun.position.copy(target.position).addScaledVector(SUN_DIRECTION, 60);
    this.dome.position.copy(camera);
    this.clouds.rotation.y += seconds * 0.004;
  }

  dispose() {
    disposeTree(this.root);
    this.sun.dispose();
  }
}

function makeDome() {
  const material = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: {
      top: { value: new THREE.Color('#79b8d9') },
      middle: { value: new THREE.Color('#c4e0dc') },
      horizon: { value: new THREE.Color(HORIZON) },
      sun: { value: SUN_DIRECTION },
    },
    vertexShader: `
      varying vec3 direction;
      void main() {
        direction = position;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }`,
    fragmentShader: `
      uniform vec3 top;
      uniform vec3 middle;
      uniform vec3 horizon;
      uniform vec3 sun;
      varying vec3 direction;
      #include <common>
      void main() {
        vec3 look = normalize(direction);
        vec3 color = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
        color = mix(color, top, smoothstep(0.15, 0.75, look.y));
        float near = max(dot(look, sun), 0.0);
        color = mix(color, vec3(1.0, 0.95, 0.8), smoothstep(0.9975, 0.998, near) + pow(near, 24.0) * 0.35);
        gl_FragColor = vec4(color, 1.0);
        #include <colorspace_fragment>
      }`,
  });
  const dome = new THREE.Mesh(new THREE.SphereGeometry(400, 32, 24), material);
  dome.frustumCulled = false;
  dome.renderOrder = -1;
  return dome;
}

function makeClouds() {
  const random = createRandom(12);
  const group = new THREE.Group();
  const material = new THREE.MeshBasicMaterial({ color: '#fffaf0', fog: false, side: THREE.DoubleSide });
  for (let i = 0; i < 11; i++) {
    const length = 5 + Math.floor(random() * 3);
    const puffs = Array.from({ length }, (_, puff) => {
      // Biggest in the middle, and all resting on the same flat bottom
      const middle = 1 - Math.abs((puff + 0.5) / length - 0.5) * 1.5;
      const size = between(random, 8, 13) * middle + 2;
      const x = (puff - (length - 1) / 2) * 8 + between(random, -2, 2);
      return new THREE.SphereGeometry(size, 20, 14, 0, Math.PI * 2, 0, Math.PI / 2)
        .scale(1.15, 0.95, 0.8)
        .translate(x, 0, 0);
    });
    const cloud = new THREE.Mesh(mergeGeometries(puffs), material);
    const angle = (i / 11) * Math.PI * 2 + random() * 0.4;
    cloud.position.set(Math.cos(angle) * 250, between(random, 48, 110), Math.sin(angle) * 250);
    cloud.rotation.y = -angle + Math.PI / 2;
    cloud.scale.setScalar(between(random, 0.6, 1.25));
    group.add(cloud);
  }
  return group;
}

/** How far away the other islands are, in metres. */
const FAR = 380;

/** Other islands along the horizon, too far away for more than their outline: hazy hills, with woods on top. */
function makeFarIslands() {
  const random = createRandom(40);
  const haze = new THREE.Color(HORIZON);
  const places: number[] = [];
  const colors: number[] = [];
  const corners: number[] = [];

  /** A row of hills around `middle`, in radians, as an outline that starts at the water. */
  const ridge = (middle: number, width: number, height: number, distance: number, color: THREE.Color) => {
    const hills = Array.from({ length: 4 }, () => ({
      at: between(random, 0.15, 0.85),
      wide: between(random, 0.12, 0.26),
      high: between(random, 0.35, 1),
    }));
    const shift = random() * 100;
    const steps = 160;
    const first = places.length / 3;
    for (let i = 0; i <= steps; i++) {
      const part = i / steps;
      const hill = hills.reduce((sum, { at, wide, high }) => sum + high * Math.exp(-(((part - at) / wide) ** 2)), 0);
      // Down to the beach at both ends
      const shore = Math.sin(part * Math.PI) ** 0.7;
      const along = part * width * distance + shift;
      const trees = Math.abs(Math.sin(along * 0.9)) * 0.5 + Math.abs(Math.sin(along * 0.53 + 1)) * 0.6;
      const top = shore * (height * Math.min(1.2, hill * 0.7) + trees * Math.min(1, shore * 1.5));
      const angle = middle + (part - 0.5) * width;
      const [x, z] = [Math.cos(angle) * distance, Math.sin(angle) * distance];
      places.push(x, -2, z, x, top, z);
      // The haze is thickest right above the water
      const clear = Math.min(1, top / 26);
      for (const { r, g, b } of [haze.clone().lerp(color, 0.35), haze.clone().lerp(color, 0.55 + clear * 0.45)]) {
        colors.push(r, g, b);
      }
      if (i === steps) continue;
      const a = first + i * 2;
      corners.push(a, a + 1, a + 2, a + 1, a + 3, a + 2);
    }
  };

  for (const [middle, width, height] of [
    [0.5, 0.34, 15],
    [1.95, 0.2, 9],
    [2.75, 0.42, 19],
    [4.2, 0.26, 12],
    [5.35, 0.36, 16],
  ] as const) {
    ridge(middle, width, height, FAR + 12, new THREE.Color('#c3d3bf'));
    ridge(middle + width * between(random, -0.3, 0.3), width * 0.7, height * 0.6, FAR, new THREE.Color('#a5c2b0'));
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geometry.setIndex(corners);
  // They come with their own haze
  return new THREE.Mesh(
    geometry,
    new THREE.MeshBasicMaterial({ vertexColors: true, fog: false, side: THREE.DoubleSide }),
  );
}
