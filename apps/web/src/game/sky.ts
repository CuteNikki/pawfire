import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { between, createRandom } from '@campfire/shared';
import type { Settings } from '@/settings';

import { Aurora } from './aurora';
import { Daylight, tinted } from './daylight';
import { LayeredShadow } from './layered-shadow';
import { disposeTree } from './toon';

const SHADOW_PIXELS = 2048;
/** The haze in front of the other islands is painted in this color, which the time of day then changes. */
const HORIZON = '#fde3bf';
/** What an aurora does to the light that comes from the sky: its color, how much of it, and how much brighter it gets. */
const AURORA = { color: new THREE.Color('#5ff0a8'), share: 0.5, brighter: 0.15 };

/** Light, air and everything in the distance. */
export class Sky {
  readonly root = new THREE.Group();
  readonly fog = new THREE.Fog(HORIZON, 45, 260);
  /** The time of day everyone sees, up to 24. */
  hour = 12;
  /** Whether there's one tonight. */
  aurora = false;
  private daylight = new Daylight();
  /** The moon at night. */
  private sun = new THREE.DirectionalLight();
  private air = new THREE.HemisphereLight();
  private shadow = new LayeredShadow();
  private dome = makeDome(this.daylight);
  private islands = makeFarIslands();
  private lights = new Aurora();
  private clouds: THREE.Group;
  private detail = 1;

  constructor() {
    this.sun.shadow = this.shadow;
    this.sun.castShadow = true;
    this.shadow.mapSize.set(SHADOW_PIXELS, SHADOW_PIXELS);
    this.shadow.bias = -0.00008;

    this.clouds = makeClouds();
    this.root.add(this.sun, this.sun.target, this.air, this.dome, this.lights.root, this.clouds, this.islands);
  }

  setShadows(shadows: Settings['shadows']) {
    const { shadow } = this;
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
    this.shadow.reach = reach;
    // Coarser shadows need more distance from the surface they fall on, or they leave scratches on it
    this.shadow.normalBias = (reach * 0.0028) / this.detail;
  }

  /** How dark it is, from 0 by day to 1 at night. */
  get dark() {
    return this.daylight.light.dark;
  }

  /** Keeps the shadows around the player and the sky around the camera. */
  update(seconds: number, player: THREE.Vector3, camera: THREE.Vector3) {
    this.shadow.center.copy(player);
    this.dome.position.copy(camera);
    this.lights.root.position.copy(camera);
    this.clouds.rotation.y += seconds * 0.004;

    const { daylight, sun, air } = this;
    const { light } = daylight;
    daylight.update(this.hour, seconds);
    sun.position.copy(daylight.source);
    sun.color.copy(light.sun);
    sun.intensity = light.sunlight;
    // Not before the last of the sunset is gone
    this.lights.update(this.aurora ? THREE.MathUtils.smoothstep(light.dark, 0.7, 1) : 0, seconds);
    const { strength } = this.lights;
    air.color.copy(light.above).lerp(AURORA.color, strength * AURORA.share);
    air.groundColor.copy(light.below);
    air.intensity = light.air * (1 + strength * AURORA.brighter);
    this.fog.color.copy(light.horizon);
    // Whatever turns the haze into that of now
    const { r, g, b } = light.horizon;
    this.islands.material.color.setRGB(r / HAZE.r, g / HAZE.g, b / HAZE.b, THREE.ColorManagement.workingColorSpace);
    this.dome.material.uniforms.dark!.value = light.dark;
    this.dome.material.uniforms.time!.value += seconds;
  }

  dispose() {
    disposeTree(this.root);
    this.sun.dispose();
  }
}

function makeDome({ light, sun, moon }: Daylight) {
  const material = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    uniforms: {
      top: { value: light.top },
      middle: { value: light.middle },
      horizon: { value: light.horizon },
      glow: { value: light.sun },
      sun: { value: sun },
      moon: { value: moon },
      dark: { value: 0 },
      time: { value: 0 },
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
      uniform vec3 glow;
      uniform vec3 sun;
      uniform vec3 moon;
      uniform float dark;
      uniform float time;
      varying vec3 direction;
      #include <common>

      // One in a few cells has a star, somewhere in it
      float stars(vec3 look) {
        vec3 at = look * 70.0;
        vec3 cell = floor(at);
        vec3 any = fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)), dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
        if (any.x > 0.07) return 0.0;
        float size = 0.07 + any.y * any.y * 0.16;
        vec3 middle = 0.25 + fract(any * 57.0) * 0.5;
        float near = 1.0 - smoothstep(size * 0.4, size, length(at - cell - middle));
        return near * (0.75 + 0.25 * sin(time * (1.0 + any.z * 2.0) + any.y * 40.0));
      }
      void main() {
        vec3 look = normalize(direction);
        vec3 color = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
        color = mix(color, top, smoothstep(0.15, 0.75, look.y));
        float near = max(dot(look, sun), 0.0);
        vec3 bright = mix(glow, vec3(1.0, 0.95, 0.8), 0.6);
        color = mix(color, bright, (smoothstep(0.9975, 0.998, near) + pow(near, 24.0) * 0.35) * (1.0 - smoothstep(0.7, 1.0, dark)));

        float night = smoothstep(0.35, 1.0, dark);
        if (night > 0.0) {
          color += stars(look) * night * smoothstep(0.02, 0.3, look.y) * vec3(0.95, 0.97, 1.0);
          float beside = max(dot(look, moon), 0.0);
          color += pow(beside, 60.0) * 0.16 * night * vec3(0.75, 0.85, 1.0);
          // Seen from the moon: to its right, and up
          vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon));
          vec2 spot = vec2(dot(look, right), dot(look, cross(moon, right))) / 0.055;
          float full = (1.0 - smoothstep(0.97, 1.0, length(spot))) * step(0.0, dot(look, moon));
          float shade = 1.0 - smoothstep(0.86, 0.9, length(spot - vec2(0.42, 0.16)));
          float craters = 1.0 - smoothstep(0.13, 0.15, length(spot + vec2(0.62, 0.1)));
          craters += 1.0 - smoothstep(0.08, 0.1, length(spot + vec2(0.45, -0.52)));
          craters += 1.0 - smoothstep(0.06, 0.08, length(spot + vec2(0.4, 0.62)));
          vec3 face = mix(vec3(1.0, 0.97, 0.86), vec3(0.88, 0.86, 0.82), min(1.0, craters));
          color = mix(color, mix(face, color * 1.25, shade), full * night);
        }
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
  const material = tinted(new THREE.MeshBasicMaterial({ color: '#fffaf0', fog: false, side: THREE.DoubleSide }));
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

const HAZE = new THREE.Color(HORIZON);
/** How far away the other islands are, in metres. */
const FAR = 380;

/** Other islands along the horizon, too far away for more than their outline: hazy hills, with woods on top. */
function makeFarIslands() {
  const random = createRandom(40);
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
      for (const { r, g, b } of [HAZE.clone().lerp(color, 0.35), HAZE.clone().lerp(color, 0.55 + clear * 0.45)]) {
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
