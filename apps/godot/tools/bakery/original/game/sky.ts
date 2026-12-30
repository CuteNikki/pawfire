import * as THREE from 'three';

import { between, createRandom, STRIKES, type Lightning } from '@campfire/shared';
import type { Settings } from '@/settings';

import { Aurora } from './aurora';
import { Clouds } from './clouds';
import { Daylight, FLASH } from './daylight';
import { castStill } from './fire-light';
import { land } from './here';
import { LayeredShadow } from './layered-shadow';
import { changeShader } from './scatter';
import { sharedTime } from './shared-time';
import { disposeTree } from './toon';

const SHADOW_PIXELS = 2048;
/** The haze in front of the other islands is painted in this color, which the time of day then changes. */
const HORIZON = '#fde3bf';
/** What an aurora does to the light that comes from the sky: its color, how much of it, and how much brighter it gets. */
const AURORA = { color: new THREE.Color('#5ff0a8'), share: 0.5, brighter: 0.15 };

/**
 * From where on things fade into the distance, and where they're gone, in metres: usually, and in thick fog. From high
 * up, people see further, by `rises` for every metre. That is what brings the end of the sea close to the horizon.
 */
const SIGHT = {
  clear: { near: 45, far: 260, rises: { near: 5, far: 20 } },
  fog: { near: 2.5, far: 46, rises: { near: 0.06, far: 0.21 } },
};
/** Below `from`, in metres, it's as usual, with the camera above a player on a hill. Above `to`, it stays the same. */
const ABOVE = { from: 14, to: 126 };
/** The furthest anyone sees, in metres. */
export const FARTHEST_SIGHT = SIGHT.clear.far + (ABOVE.to - ABOVE.from) * SIGHT.clear.rises.far;
/** Less than this can't be seen. */
const SMALL = 0.01;
/** Lightning goes from the clouds down to the sea: how wide it is there, how much further it glows, in metres, and how bright. */
const BOLT = { wide: 0.9, glows: 7, bright: 0.2 };
/**
 * Close by, it strikes this far off the beach, in metres. Otherwise it's in the distance, wherever the player goes.
 * It bends after every `piece`.
 */
const CLOSE = { off: 30, step: 4, most: 300, tall: 190, scale: 0.75, piece: [0.8, 2.8] } as const;
const DISTANT = { away: 330, tall: 250, scale: 1, piece: [3, 11] } as const;
/** How high up the clouds light up around it, seen from below, in radians. */
const GLOWS_AT = 0.42;
/** How much brighter a flash makes the light that gets everywhere, and the haze. */
const LIT = { air: 2.6, haze: 0.4 };

/**
 * A rainbow over the woods behind the camp: how far below the horizon its middle is, how far it is from there to its outer
 * edge, and how wide it is, in radians. Low enough to be seen by someone who looks at their character.
 */
const RAINBOW = { below: 0.2, reach: 0.5, wide: 0.1, bright: 0.55 };

/** Static shadows are drawn again after this many seconds, for the sun, or once the player is this far away, in metres. */
const STILL = { lasts: 0.5, away: 1 };

/** Light, air and everything in the distance. */
export class Sky {
  readonly root = new THREE.Group();
  readonly fog = new THREE.Fog(HORIZON, SIGHT.clear.near, SIGHT.clear.far);
  /** The time of day everyone sees, up to 24. */
  hour = 12;
  /** Whether there's one tonight: only where the sky is clear, or in any weather. */
  aurora: 'none' | 'clear' | 'always' = 'none';
  /** Whether there's a rainbow by day. */
  rainbow = false;
  /** What the weather makes of it, each from 0 to 1. */
  weather = { overcast: 0, gloom: 0, haze: 0, bolt: 0, flash: 0 };
  /** The last lightning. */
  lightning: Lightning | null = null;
  private bolt = makeBolt();
  private daylight = new Daylight();
  /** The moon at night. */
  private sun = new THREE.DirectionalLight();
  private air = new THREE.HemisphereLight();
  readonly shadow = new LayeredShadow();
  private dome = makeDome(this.daylight);
  private islands = makeFarIslands();
  private lights = new Aurora();
  readonly clouds = new Clouds(this.daylight);
  private detail = 1;
  /** Whether the shadows go along with everything that moves. */
  private follows = true;
  /** Whether the shadows are static, and how long ago they were drawn, in seconds. */
  private still = false;
  private age = 0;

  constructor() {
    this.sun.shadow = this.shadow;
    this.sun.castShadow = true;
    this.shadow.mapSize.set(SHADOW_PIXELS, SHADOW_PIXELS);
    this.shadow.bias = -0.00008;

    this.root.add(
      this.sun,
      this.sun.target,
      this.air,
      this.dome,
      this.lights.root,
      this.clouds.root,
      this.islands,
      this.bolt,
    );
  }

  setShadows(shadows: Settings['shadows']) {
    const { shadow } = this;
    // Without any shadows at all, toon materials would take the sun for a lamp
    shadow.intensity = shadows === 'off' ? 0 : 1;
    this.still = shadows === 'static';
    this.age = Infinity;
    castStill(shadow, this.still);
    this.follows = shadows !== 'off' && !this.still;
    shadow.keeps = this.follows;
    // Drawn that rarely, static ones can be as fine
    this.detail = shadows === 'simple' || shadows === 'off' ? 0.5 : 1;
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
    if (this.shadow.reach !== reach) this.age = Infinity;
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
    this.moveShadows(seconds, player);
    this.dome.position.copy(camera);
    this.lights.root.position.copy(camera);
    this.clouds.update();

    const { daylight, sun, air, fog, weather } = this;
    const { overcast, haze, flash } = weather;
    const { light } = daylight;
    daylight.update(this.hour, seconds, weather);
    sun.position.copy(daylight.source);
    sun.color.copy(light.sun);
    sun.intensity = light.sunlight;
    // Not before the last of the sunset is gone
    const shown = { none: 0, clear: 1 - overcast, always: 1 }[this.aurora];
    this.lights.update(THREE.MathUtils.smoothstep(light.dark, 0.7, 1) * shown, seconds);
    const { strength } = this.lights;
    air.color.copy(light.above).lerp(AURORA.color, strength * AURORA.share);
    air.color.lerp(FLASH.color, flash * FLASH.share);
    air.groundColor.copy(light.below);
    air.intensity = light.air * (1 + strength * AURORA.brighter) + flash * LIT.air;
    fog.color.copy(light.horizon).lerp(FLASH.color, flash * LIT.haze);
    // Each step of the way halves it again, as a few metres more hardly matter far away
    const above = THREE.MathUtils.clamp(camera.y, ABOVE.from, ABOVE.to) - ABOVE.from;
    for (const end of ['near', 'far'] as const) {
      const [clear, thick] = [SIGHT.clear, SIGHT.fog].map((sight) => sight[end] + above * sight.rises[end]);
      fog[end] = clear! ** (1 - haze) * thick! ** haze;
    }
    // As small and as close as they are, they move along as if they were that far away, and stand where the sea ends
    const { away, seems, stands } = ISLANDS;
    this.islands.position.copy(camera).multiplyScalar(1 - away / seems);
    this.islands.position.y = camera.y * (1 - away / (fog.far * stands));
    // Whatever turns the haze into that of now
    const { r, g, b } = light.horizon;
    this.islands.material.color.setRGB(r / HAZE.r, g / HAZE.g, b / HAZE.b, THREE.ColorManagement.workingColorSpace);
    this.islands.material.opacity = 1 - haze;
    this.islands.visible = haze < 0.98;
    // Nobody sees them behind a sky full of clouds
    this.clouds.haze = Math.max(haze, THREE.MathUtils.smoothstep(overcast, 0.6, 0.9));
    const { uniforms } = this.dome.material;
    uniforms.dark!.value = light.dark;
    uniforms.time!.value = sharedTime.short;
    const bow = this.rainbow ? RAINBOW.bright * (1 - light.dark) * (1 - overcast * 0.6) * (1 - haze) : 0;
    uniforms.rainbow!.value += (bow - uniforms.rainbow!.value) * (1 - Math.exp(-seconds));
    const { x, z } = land.winter.tree;
    (uniforms.bow!.value as THREE.Vector3).set(x, -Math.hypot(x, z) * Math.tan(RAINBOW.below), z).normalize();
    for (const key of ['overcast', 'haze', 'bolt', 'flash'] as const) uniforms[key]!.value = weather[key];
    this.strike(camera);
  }

  /** Static ones stay where they are for a while, which is a lot less to draw. */
  private moveShadows(seconds: number, player: THREE.Vector3) {
    const { shadow } = this;
    shadow.autoUpdate = shadow.coarse.autoUpdate = this.follows;
    this.age += seconds;
    if (this.still && this.age < STILL.lasts && shadow.center.distanceTo(player) < STILL.away) return;
    shadow.center.copy(player);
    this.age = 0;
    if (this.still) shadow.needsUpdate = true;
  }

  /** Shows a bolt of lightning for as long as it glows. Beyond the horizon, only the clouds light up. */
  private strike(camera: THREE.Vector3) {
    const { bolt, lightning } = this;
    const { bolt: glow, haze } = this.weather;
    bolt.visible = false;
    if (!lightning || glow < SMALL) return;
    const { turn, far, shape } = lightning;
    const isClose = far < STRIKES.close;
    if (bolt.userData.shape !== shape) {
      bolt.userData.shape = shape;
      const { corners, colors } = boltShape(shape, isClose ? CLOSE : DISTANT);
      bolt.geometry.setAttribute('position', new THREE.Float32BufferAttribute(corners, 3));
      bolt.geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 4));
      if (isClose) bolt.position.copy(offTheBeach(turn));
    }
    const [x, z] = [Math.sin(turn), Math.cos(turn)];
    if (!isClose) bolt.position.set(camera.x + x * DISTANT.away, 0, camera.z + z * DISTANT.away);
    // It's flat, so it faces the player
    bolt.rotation.y = Math.atan2(camera.x - bolt.position.x, camera.z - bolt.position.z);
    bolt.material.opacity = Math.min(1, glow * 1.4);
    bolt.visible = far < STRIKES.seen && haze < 0.9;
    const struck = this.dome.material.uniforms.struck!.value as THREE.Vector3;
    struck
      .subVectors(bolt.position, camera)
      .setY(0)
      .normalize()
      .multiplyScalar(Math.cos(GLOWS_AT))
      .setY(Math.sin(GLOWS_AT));
  }

  dispose() {
    disposeTree(this.root);
    this.sun.dispose();
  }
}

/** Where lightning strikes that's close: in the sea, off the beach in that direction. */
function offTheBeach(turn: number) {
  let away = 0;
  const at = new THREE.Vector3();
  do at.set(Math.sin(turn) * away, 0, Math.cos(turn) * away);
  while (land.coastDistance(at.x, at.z) < CLOSE.off && (away += CLOSE.step) < CLOSE.most);
  return at;
}

/** A crooked line down to the sea, with a few branches, as thin triangles in a glow that fades to both sides. */
function boltShape(seed: number, { tall, scale, piece: [short, long] }: typeof CLOSE | typeof DISTANT) {
  const random = createRandom(seed);
  const corners: number[] = [];
  const colors: number[] = [];
  /** A piece from one height to the next, between `left` and `right` of the line, each with how bright it is there. */
  const strip = (
    [x, y, wide]: number[],
    [nextX, nextY, thinner]: number[],
    [left, leftBright]: number[],
    [right, rightBright]: number[],
  ) => {
    const spots = [
      [x! + left! * wide!, y!, leftBright!],
      [x! + right! * wide!, y!, rightBright!],
      [nextX! + left! * thinner!, nextY!, leftBright!],
      [nextX! + right! * thinner!, nextY!, rightBright!],
    ] as const;
    for (const i of [0, 1, 2, 1, 3, 2] as const) {
      const [cornerX, cornerY, bright] = spots[i];
      corners.push(cornerX, cornerY, 0);
      colors.push(1, 1, 1, bright);
    }
  };
  const line = (from: [number, number, number], end: number, leans: number, branches: number) => {
    let at = from;
    while (at[1] > end) {
      const down = between(random, short, long);
      const next: typeof at = [at[0] + (between(random, -1, 1) + leans) * down, at[1] - down, at[2] * 0.97];
      strip(at, next, [-1, 1], [1, 1]);
      strip(at, next, [-BOLT.glows, 0], [0, BOLT.bright]);
      strip(at, next, [0, BOLT.bright], [BOLT.glows, 0]);
      if (branches && random() < 0.13)
        line(
          [next[0], next[1], next[2] * 0.5],
          Math.max(0, next[1] - between(random, 2.5, 6) * long),
          (random() < 0.5 ? -1 : 1) * between(random, 0.35, 0.8),
          branches - 1,
        );
      at = next;
    }
  };
  line([0, tall, BOLT.wide * scale], -4, between(random, -0.15, 0.15), 2);
  return { corners, colors };
}

function makeBolt() {
  const bolt = new THREE.Mesh(
    new THREE.BufferGeometry(),
    new THREE.MeshBasicMaterial({
      color: '#e9ebff',
      vertexColors: true,
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      fog: false,
      side: THREE.DoubleSide,
      forceSinglePass: true,
    }),
  );
  bolt.visible = false;
  bolt.frustumCulled = false;
  return bolt;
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
      overcast: { value: 0 },
      haze: { value: 0 },
      bolt: { value: 0 },
      flash: { value: 0 },
      struck: { value: new THREE.Vector3(0, 1, 0) },
      rainbow: { value: 0 },
      bow: { value: new THREE.Vector3(0, 0, 1) },
    },
    vertexShader: `
      varying vec3 direction;
      void main() {
        direction = position;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        ${BEHIND_ALL}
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
      uniform float overcast;
      uniform float haze;
      uniform float bolt;
      uniform float flash;
      uniform vec3 struck;
      uniform float rainbow;
      uniform vec3 bow;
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
      // Thin veils of ice high above the clouds, drawn out by the wind
      float wisps(vec3 look) {
        vec2 at = look.xz / (look.y + 0.12) + time * 0.0016;
        at += (noise(at * 1.1) - 0.5) * vec2(0.3, 0.22);
        float strands = noise(at * vec2(1.1, 5.0)) * 0.5 + noise(at * vec2(2.6, 13.0) + 7.0) * 0.3 + noise(at * vec2(6.0, 31.0)) * 0.2;
        return smoothstep(0.4, 0.95, strands) * smoothstep(0.42, 0.75, noise(at * 0.8 + 3.0)) * smoothstep(0.06, 0.3, look.y);
      }
      // A cover of clouds from one side to the other: how thick it is, and how bright
      vec2 cover(vec3 look) {
        vec2 at = look.xz / (max(look.y, 0.0) + 0.2) * 1.3 + time * 0.012;
        at += (noise(at * 0.9) - 0.5) * 0.5;
        float heaps = noise(at) * 0.5 + noise(at * 2.3 + 5.0) * 0.28 + noise(at * 5.1 - time * 0.02) * 0.15 + noise(at * 11.0) * 0.07;
        return vec2(smoothstep(0.98 - overcast * 1.05, 1.22 - overcast * 1.05, heaps), heaps);
      }
      // Its color from the outside, at 0, to the inside, at 1
      vec3 spectrum(float at) {
        vec3 colors[6] = vec3[6](
          vec3(0.9, 0.12, 0.14), vec3(1.0, 0.42, 0.08), vec3(1.0, 0.8, 0.12),
          vec3(0.2, 0.72, 0.25), vec3(0.12, 0.42, 0.95), vec3(0.45, 0.2, 0.8));
        float place = clamp(at, 0.0, 1.0) * 5.0;
        int first = int(min(4.0, floor(place)));
        return mix(colors[first], colors[first + 1], smoothstep(0.2, 0.8, place - float(first)));
      }
      void main() {
        vec3 look = normalize(direction);
        vec3 color = mix(horizon, middle, smoothstep(0.0, 0.22, look.y));
        color = mix(color, top, smoothstep(0.15, 0.75, look.y));
        // Barely there at night
        vec3 veil = mix(mix(vec3(1.0), glow, 0.35), horizon, smoothstep(0.4, 1.0, dark));
        color = mix(color, veil, wisps(look) * mix(0.5, 0.3, dark));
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
        if (rainbow > 0.001) {
          float at = (${RAINBOW.reach.toFixed(3)} - acos(clamp(dot(look, bow), -1.0, 1.0))) / ${RAINBOW.wide.toFixed(3)};
          float there = smoothstep(-0.12, 0.12, at) * (1.0 - smoothstep(0.88, 1.15, at));
          color = mix(color, spectrum(at), there * rainbow * smoothstep(-0.01, 0.1, look.y));
        }
        if (overcast > 0.001) {
          vec2 clouds = cover(look);
          vec3 grey = mix(middle, horizon, 0.45) * (0.62 + clouds.y * 0.72);
          color = mix(color, grey, clouds.x * smoothstep(-0.02, 0.22, look.y));
        }
        color = mix(color, horizon, haze * (1.0 - smoothstep(0.1, 1.0, look.y) * 0.45));
        if (bolt > 0.0) {
          // The clouds light up from within, most of all where it is
          float near = pow(max(dot(look, struck), 0.0), 9.0);
          float heaps = cover(look).y;
          color += vec3(0.62, 0.64, 0.8) * (flash * 0.4 + bolt * near * heaps * heaps * 1.7);
        }
        gl_FragColor = vec4(color, 1.0);
        #include <colorspace_fragment>
      }`,
  });
  const dome = new THREE.Mesh(new THREE.SphereGeometry(400, 32, 24), material);
  dome.frustumCulled = false;
  // Once everything solid is drawn, as it would be worked out for the whole picture otherwise, also where nobody sees it
  dome.renderOrder = 1;
  return dome;
}

/** For what's further away than anything else, however close it's drawn: the far end of the island may be behind it. */
const BEHIND_ALL = 'gl_Position.z = gl_Position.w;';

const HAZE = new THREE.Color(HORIZON);
/**
 * How far away the other islands are, and how far away they seem to be for someone who moves, in metres. They stand at
 * this share of the way to where the sea is gone, however high up it's seen from. The haze above the water hides
 * everything below `clears`.
 */
const ISLANDS = { away: 380, seems: 2500, stands: 0.85, clears: 4 };

/** Other islands along the horizon, too far away for more than their outline: hazy hills, with woods on top. */
function makeFarIslands() {
  const random = createRandom(40);
  const places: number[] = [];
  const colors: number[] = [];
  const corners: number[] = [];

  /** Below the water, in metres. */
  const BOTTOM = -2;

  /** A row of hills around `middle`, in radians, as an outline that rises out of the haze. */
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
      // The haze is thickest right above the water
      const clear = Math.min(1, top / 26);
      const shown = Math.min(1, (top - BOTTOM) / (ISLANDS.clears - BOTTOM));
      const rows = [
        { y: BOTTOM, hue: 0.35, shown: 0 },
        { y: Math.min(top, ISLANDS.clears), hue: 0.4, shown },
        { y: top, hue: 0.55 + clear * 0.45, shown },
      ];
      for (const { y, hue, shown } of rows) {
        const { r, g, b } = HAZE.clone().lerp(color, hue);
        places.push(x, y, z);
        colors.push(r, g, b, shown);
      }
      if (i === steps) continue;
      for (const a of [first + i * 3, first + i * 3 + 1]) corners.push(a, a + 1, a + 3, a + 1, a + 4, a + 3);
    }
  };

  for (const [middle, width, height] of [
    [0.5, 0.34, 15],
    [1.95, 0.2, 9],
    [2.75, 0.42, 19],
    [4.2, 0.26, 12],
    [5.35, 0.36, 16],
  ] as const) {
    ridge(middle, width, height, ISLANDS.away + 12, new THREE.Color('#c3d3bf'));
    ridge(
      middle + width * between(random, -0.3, 0.3),
      width * 0.7,
      height * 0.6,
      ISLANDS.away,
      new THREE.Color('#a5c2b0'),
    );
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(places, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 4));
  geometry.setIndex(corners);
  // They come with their own haze
  const material = new THREE.MeshBasicMaterial({
    vertexColors: true,
    fog: false,
    side: THREE.DoubleSide,
    // Three.js would draw the back and the front one after the other, and look for the shader of each in every frame
    forceSinglePass: true,
    transparent: true,
    depthWrite: false,
  });
  const islands = new THREE.Mesh(
    geometry,
    changeShader(material, 'far islands', (shader) => {
      shader.vertexShader = shader.vertexShader.replace(
        '#include <project_vertex>',
        `#include <project_vertex>\n${BEHIND_ALL}`,
      );
    }),
  );
  islands.frustumCulled = false;
  // Before everything else that can be seen through, the sea and its haze above all
  islands.renderOrder = -2;
  return islands;
}
