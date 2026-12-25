import * as THREE from 'three';

import type { Settings } from '@/settings';

/** For what only the sun has shadows of: a fire would have to draw all of it six more times. */
export const SUN_ONLY = 2;
/** For what always stands in the same place, which is all that static shadows are of. */
const STILL = 4;
/** For nothing, as a shadow only has layers of its own if it has more than the first one. */
const UNUSED = 3;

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

/** Marks everything in a group as standing still, right where it is now. */
export const keepStill = (root: THREE.Object3D) =>
  root.traverse((part) => {
    part.layers.enable(STILL);
    part.updateMatrix();
    part.matrixAutoUpdate = false;
  });
/** Has a light only cast the shadows of that, or of everything. */
export function castStill(shadow: THREE.LightShadow, only: boolean) {
  shadow.camera.layers.set(only ? STILL : 0);
}

/** Turns the shadows of a light on or off. Static ones are only the sun's, as lamps and fires flicker. They're this many pixels wide when they're fine, and half of that otherwise. */
export function setLightShadows(light: THREE.PointLight, shadows: Settings['shadows'], fine: number) {
  const { shadow } = light;
  light.castShadow = shadows === 'simple' || shadows === 'fine';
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
  private middle = new THREE.Vector3();

  constructor(x: number, y: number, z: number) {
    this.middle.set(x, y, z);
    this.light.position.copy(this.middle);
    const { shadow } = this.light;
    shadow.mapSize.setScalar(SHADOW_PIXELS);
    shadow.camera.near = 0.15;
    shadow.camera.layers.enable(UNUSED);
    shadow.normalBias = 0.02;
    // Softer than the sun's, as a fire is much bigger for how far away it is
    shadow.radius = 5;
  }

  setShadows(shadows: Settings['shadows']) {
    setLightShadows(this.light, shadows, SHADOW_PIXELS);
  }

  /** `away` is how far the player is from it, in metres. */
  update(time: number, away: number) {
    const { light } = this;
    const { usual, flicker } = BRIGHTNESS;
    light.intensity = usual + (Math.sin(time * 11) + Math.sin(time * 7.3)) * flicker;
    light.position.set(Math.sin(time * 8.1), Math.sin(time * 6.7), Math.sin(time * 9.7)).multiplyScalar(WANDER);
    light.position.add(this.middle);
    light.shadow.intensity = 1 - THREE.MathUtils.smoothstep(away, SEEN.from, SEEN.to);
    light.shadow.autoUpdate = light.shadow.intensity > 0;
  }

  dispose() {
    this.light.dispose();
  }
}
