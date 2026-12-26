import * as THREE from 'three';

import type { Settings } from '@/settings';

import type { Glowing } from './lamp';

/** For what only the sun has shadows of: a fire would have to draw all of it six more times. */
export const SUN_ONLY = 2;
/** For what always stands in the same place, which is all that static shadows are of. */
const STILL = 4;
/** For nothing, as a shadow only has layers of its own if it has more than the first one. */
const UNUSED = 3;
/** Has a light cast no shadows of what only the sun has some of. Without that, they'd be of all that the camera sees. */
export const skipSunOnly = (shadow: THREE.LightShadow) => shadow.camera.layers.enable(UNUSED);

/** How bright it is on average, and how far it flickers up and down from there. */
const BRIGHTNESS = { usual: 16, flicker: 1.6 };
/** How far it wanders as the flames do, in metres, which its shadows show best. */
const WANDER = 0.025;
/** How far its light gets, in metres, and how quickly it fades on the way. By day it needs some help to be seen. */
const REACH = 12;
const FADES = 1.25;
/** From this far away, in metres, its shadows fade, until they are gone and don't have to be drawn. */
const SEEN = { from: 22, to: 28 };
const SHADOW_PIXELS = 1024;
/** How long it takes to go out in one fire, and to light up in another one, in seconds. */
const MOVES = 0.5;

/** Marks everything in a group as standing still, right where it is now. */
export const keepStill = (root: THREE.Object3D) =>
  root.traverse((part) => {
    part.layers.enable(STILL);
    part.updateMatrix();
    part.matrixAutoUpdate = false;
  });
export const isStill = ({ layers }: THREE.Object3D) => layers.isEnabled(STILL);
/** Has a light only cast the shadows of that, or of everything. */
export function castStill(shadow: THREE.LightShadow, only: boolean) {
  shadow.camera.layers.set(only ? STILL : 0);
}

/** Whether fires and lamps have shadows, too. */
export const isCastByAll = (shadows: Settings['shadows']) => shadows === 'simple' || shadows === 'fine';

/** Turns the shadows of a light on or off. Static ones are only the sun's, as lamps and fires flicker. They're this many pixels wide when they're fine, and half of that otherwise. */
export function setLightShadows(light: THREE.PointLight, shadows: Settings['shadows'], fine: number) {
  const { shadow } = light;
  light.castShadow = isCastByAll(shadows);
  const pixels = shadows === 'simple' ? fine / 2 : fine;
  if (shadow.mapSize.x === pixels) return;
  shadow.mapSize.setScalar(pixels);
  // Another one of the new size is made for the next frame
  shadow.map?.dispose();
  shadow.map = null;
  shadow.needsUpdate = true;
}

/** The light of a fire, which throws shadows away from it to all sides. */
export class FireLight {
  readonly light = new THREE.PointLight('#ff9a4a', BRIGHTNESS.usual, REACH, FADES);
  /** From 0 to 1: it goes out before it moves on to another fire. */
  private strength = 0;

  constructor(public fire: Glowing) {
    this.light.position.copy(fire.middle);
    const { shadow } = this.light;
    shadow.mapSize.setScalar(SHADOW_PIXELS);
    shadow.camera.near = 0.15;
    skipSunOnly(shadow);
    shadow.normalBias = 0.02;
    // Softer than the sun's, as a fire is much bigger for how far away it is
    shadow.radius = 5;
  }

  setShadows(shadows: Settings['shadows']) {
    setLightShadows(this.light, shadows, SHADOW_PIXELS);
  }

  /** `wanted` is the burning fire that is the closest to the player, whose eyes are there. */
  update(time: number, seconds: number, wanted: Glowing, eyes: THREE.Vector3) {
    this.strength = THREE.MathUtils.clamp(this.strength + (wanted === this.fire ? seconds : -seconds) / MOVES, 0, 1);
    if (this.strength === 0) this.fire = wanted;
    const { middle, glow } = this.fire;
    const away = eyes.distanceTo(middle);
    const { light } = this;
    const { usual, flicker } = BRIGHTNESS;
    light.intensity = (usual + (Math.sin(time * 11) + Math.sin(time * 7.3)) * flicker) * this.strength * glow;
    light.position.set(Math.sin(time * 8.1), Math.sin(time * 6.7), Math.sin(time * 9.7)).multiplyScalar(WANDER);
    light.position.add(middle);
    light.shadow.intensity = 1 - THREE.MathUtils.smoothstep(away, SEEN.from, SEEN.to);
    light.shadow.autoUpdate = light.shadow.intensity > 0;
  }

  dispose() {
    this.light.dispose();
  }
}
