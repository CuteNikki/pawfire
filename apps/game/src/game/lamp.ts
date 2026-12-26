import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import type { Light, Look } from '@campfire/shared';
import type { Settings } from '@/settings';

import type { Cat } from './cat';
import { smooth } from './cat-poses';
import { Flames } from './fire';
import { setLightShadows, skipSunOnly, SUN_ONLY } from './fire-light';
import { LOST_IN_FOG } from './in-fog';
import { CLOTH_PAINTS } from './looks';
import { painted } from './painted';
import { Quiet } from './quiet';
import { Pendulum } from './rope';
import { changeShader } from './scatter';
import { drawn, outlined, thinner, toon } from './toon';

/** How long it takes to get it out and to put it away, in seconds. */
const DRAW = { out: 0.55, away: 0.45 };
/** The way of the paw that holds it, seen from the chest, in metres: from the back, past the side, to the front. */
const PATH = new THREE.QuadraticBezierCurve3(
  new THREE.Vector3(0.1, 0.02, -0.17),
  new THREE.Vector3(0.56, 0.2, -0.02),
  new THREE.Vector3(0.3, 0.09, 0.17),
);
/** How much further out and up it's held while sitting, for a lantern to clear the legs, in metres. */
const SITTING = new THREE.Vector3(0.1, 0.07, -0.02);
/** The same in water that comes up to it, for every metre that gets deeper than `from`, up to `most`. */
const WADING = { from: 0.08, most: 0.24, out: 0.4 };
/** How far a torch leans away from the face of whoever holds it, to the side and to the front. */
const LEAN = { side: 0.55, ahead: 0.2 };
/** From the paw to the middle of the light, in metres. */
const MIDDLE: Record<Light, number> = { lantern: -0.168, torch: 0.33 };
/** The flames of each, as a share of a campfire's. */
const FLAME: Record<Light, { size: number; at: number }> = {
  lantern: { size: 0.085, at: -0.208 },
  torch: { size: 0.21, at: 0.255 },
};
/** How far the wind of walking blows a flame over, for every m/s, and at most. */
const BLOWN = { by: 0.13, most: 0.8 };
const HALO: Record<Light, number> = { lantern: 0.62, torch: 0.95 };

const UP = new THREE.Vector3(0, 1, 0);

/** Both are seen from the paw that holds them. What has the player's color is white here. */
const shapes = (() => {
  const [main, shade] = ['#ffffff', '#b9b0b4'];
  const tube = (top: number, bottom: number, from: number, to: number, color: string, sides = 16) =>
    painted(
      new THREE.CylinderGeometry(top, bottom, to - from, sides).translate(0, (from + to) / 2, 0).toNonIndexed(),
      color,
    );
  const bars = [0, 1, 2, 3].map((i) => {
    const angle = (i + 0.5) * (Math.PI / 2);
    return painted(
      new THREE.CylinderGeometry(0.006, 0.006, 0.11, 6)
        .translate(Math.cos(angle) * 0.062, -0.165, Math.sin(angle) * 0.062)
        .toNonIndexed(),
      shade,
    );
  });
  // A wire from one side of the cap to the other, over the top
  const [wide, thin, bend, rim] = [0.07, 0.008, -0.07, -0.106];
  const handle = [
    painted(new THREE.TorusGeometry(wide, thin, 8, 18, Math.PI).translate(0, bend, 0).toNonIndexed(), shade),
    ...[-wide, wide].flatMap((x) => [
      tube(thin, thin, rim, bend, shade, 8).translate(x, 0, 0),
      painted(new THREE.SphereGeometry(thin * 2, 10, 8).translate(x, rim, 0).toNonIndexed(), shade),
    ]),
  ];
  return {
    lantern: mergeGeometries([
      ...handle,
      tube(0.024, 0.03, -0.086, -0.064, shade),
      tube(0.03, 0.078, -0.115, -0.084, main),
      ...bars,
      tube(0.074, 0.08, -0.25, -0.216, main),
    ]),
    glass: new THREE.CapsuleGeometry(0.05, 0.035, 6, 18).translate(0, -0.166, 0),
    stick: mergeGeometries([
      tube(0.024, 0.017, -0.13, 0.19, '#a5703f', 9),
      tube(0.046, 0.026, 0.235, 0.262, '#6b4a3a', 12),
    ]),
    cloth: mergeGeometries([tube(0.034, 0.032, 0.165, 0.2, main, 12), tube(0.038, 0.035, 0.2, 0.24, shade, 12)]),
  };
})();
const wood = toon({ vertexColors: true });
const glass = new THREE.MeshBasicMaterial({ color: '#ffcf70', transparent: true, opacity: 0.42, depthWrite: false });
const halo = changeShader(
  new THREE.SpriteMaterial({
    color: '#ff9d42',
    opacity: 0.34,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
    map: drawn(64, 64, (context) => {
      const glow = context.createRadialGradient(32, 32, 0, 32, 32, 32);
      glow.addColorStop(0, 'rgba(255, 255, 255, 1)');
      glow.addColorStop(0.35, 'rgba(255, 255, 255, 0.38)');
      glow.addColorStop(1, 'rgba(255, 255, 255, 0)');
      context.fillStyle = glow;
      context.fillRect(0, 0, 64, 64);
    }),
  }),
  'fades',
  (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace('#include <fog_fragment>', LOST_IN_FOG);
  },
);

/** Someone's lantern or torch, in the left paw: the other one is for the fishing rod. */
export class Lamp {
  /** It isn't attached to the cat, so that it hangs or stands upright whatever its arm does. */
  readonly root = new Quiet();
  /** Where its light comes from, in the world. */
  readonly middle = new THREE.Vector3();
  /** Whether its owner wants to have it out. */
  on = false;
  /** Shows it to its owner, for as long as they pick one. */
  tried = false;
  kind: Light = 'lantern';
  private paint = toon({ vertexColors: true });
  private kinds: Record<Light, THREE.Group>;
  private flames = new Flames();
  private halo = new THREE.Sprite(halo);
  /** How far it's out, from 0 on its owner's back to 1 in front of them. */
  private drawn = 0;
  /** From 0 to 1, how much it sits. */
  private seated = 0;
  private paw = new THREE.Vector3();
  private grip = new THREE.Vector3();
  private before: THREE.Vector3 | null = null;
  /** How fast it moves, in m/s, a moment late. */
  private wind = new THREE.Vector3();
  private swing = new Pendulum();
  private up = new THREE.Vector3();
  private side = new THREE.Vector3();
  private ahead = new THREE.Vector3();
  private basis = new THREE.Matrix4();
  private time = Math.random() * 10;

  constructor(
    private cat: Cat,
    look: Look,
  ) {
    const line = thinner(0.6);
    const pane = new THREE.Mesh(shapes.glass, glass);
    // Over the flame behind it
    pane.renderOrder = 4;
    this.kinds = {
      lantern: new THREE.Group().add(outlined(shapes.lantern, this.paint, line, true), pane),
      torch: new THREE.Group().add(
        outlined(shapes.stick, wood, line, true),
        outlined(shapes.cloth, this.paint, line, true),
      ),
    };
    this.halo.renderOrder = 5;
    this.root.add(...Object.values(this.kinds), this.flames.root, this.halo);
    // Its own light would only see it from inside
    this.root.traverse((part) => part.layers.set(SUN_ONLY));
    this.root.visible = false;
    this.setLook(look);
  }

  setLook({ light, lightColor }: Look) {
    this.kind = light;
    this.paint.color.set(CLOTH_PAINTS[lightColor].color);
    for (const kind of Object.keys(this.kinds) as Light[]) this.kinds[kind].visible = kind === light;
  }

  /** How bright it is, from 0 to 1. It lights up once it's out. */
  get glow() {
    return smooth(0.7, 1, this.drawn);
  }

  /** Has it out already. */
  hold() {
    this.on = true;
    this.drawn = 1;
  }

  /** Before the cat moves. It's `stowed` while there's no paw left for it. */
  reach(seconds: number, stowed: boolean) {
    const out = (this.on || this.tried) && !stowed;
    this.drawn = THREE.MathUtils.clamp(this.drawn + (out ? seconds / DRAW.out : -seconds / DRAW.away), 0, 1);
    this.seated += (Number(this.cat.currentEmote === 'sit') - this.seated) * (1 - Math.exp(-8 * seconds));
    const { cat, drawn, paw } = this;
    cat.lamp = drawn > 0 ? PATH.getPoint(smooth(0, 1, drawn), paw).addScaledVector(SITTING, this.seated * drawn) : null;
    const deep = THREE.MathUtils.clamp(-cat.root.position.y - WADING.from, 0, WADING.most) * drawn;
    paw.y += deep;
    paw.x += deep * WADING.out;
  }

  /** After the cat has moved. */
  update(seconds: number) {
    const { root, cat, drawn, kind, up, side, ahead, grip, middle, flames } = this;
    root.visible = drawn > 0.1 && cat.root.visible;
    if (drawn === 0) {
      this.before = null;
      this.swing.reset();
      return;
    }
    this.time += seconds;
    cat.leftPaw(grip);
    this.feelWind(seconds);

    const { y: yaw } = cat.root.rotation;
    ahead.set(Math.sin(yaw), 0, Math.cos(yaw));
    side.set(Math.cos(yaw), 0, -Math.sin(yaw));
    if (kind === 'lantern') up.copy(grip).sub(this.swing.update(grip, -MIDDLE.lantern, seconds));
    else up.copy(UP).addScaledVector(side, LEAN.side).addScaledVector(ahead, LEAN.ahead);
    up.normalize();
    ahead.addScaledVector(up, -ahead.dot(up)).normalize();
    root.quaternion.setFromRotationMatrix(this.basis.makeBasis(side.crossVectors(up, ahead), up, ahead));
    root.position.copy(grip);
    root.scale.setScalar(smooth(0.05, 0.6, drawn));

    const { size, at } = FLAME[kind];
    const { glow } = this;
    flames.update(this.time * 1.4);
    flames.root.visible = glow > 0;
    flames.root.position.y = at;
    // It flares up as it's lit
    flames.root.scale.setScalar(Math.max(0.001, size * glow * (1 + Math.sin(glow * Math.PI) * 0.6)));
    // Flames go up, whichever way it's held, and only a lantern keeps the wind off them
    const blown = this.wind
      .clone()
      .multiplyScalar(kind === 'torch' ? -BLOWN.by : 0)
      .clampLength(0, BLOWN.most);
    flames.root.quaternion.setFromUnitVectors(UP, blown.add(UP).normalize());
    flames.root.quaternion.premultiply(root.quaternion.clone().invert());
    this.halo.position.y = MIDDLE[kind];
    this.halo.scale.setScalar(Math.max(0.001, HALO[kind] * glow * (1 + Math.sin(this.time * 9) * 0.03)));
    middle.copy(grip).addScaledVector(up, MIDDLE[kind]);
  }

  private feelWind(seconds: number) {
    const { grip, before, wind } = this;
    if (before && seconds > 0) {
      const now = grip.clone().sub(before).divideScalar(seconds).clampLength(0, 8);
      wind.lerp(now, 1 - Math.exp(-9 * seconds));
    } else if (!before) wind.set(0, 0, 0);
    this.before = grip.clone();
  }

  dispose() {
    this.root.removeFromParent();
    this.flames.dispose();
    this.paint.dispose();
  }
}

/** How many lamps can give light at once. */
const LIGHTS = 12;
const BRIGHTNESS = { usual: 2.4, flicker: 0.12 };
/** How far the light of a lamp gets, in metres, and how quickly it fades: slowly, or it'd burn out whatever is close. */
const REACH = 7.5;
const FADES = 0.5;
const SHADOW_PIXELS = 512;
/** Another lamp gets the shadows once it's this much closer, in metres. */
const CLOSER = 1.5;
/** How long a light takes to go from one lamp to another, in seconds. */
const SWITCH = 0.25;

/** Something with a light in its middle, from 0 to 1: a lamp, or a fire that is further away. */
export type Glowing = Pick<Lamp, 'glow' | 'middle'>;

/** The light of the closest lamps. Only the closest one of all has shadows. */
export class LampLights {
  readonly root = new THREE.Group();
  /** All of those in use are there all the time, as every material has to be made anew for another number of them. */
  private used = LIGHTS;
  private slots = Array.from({ length: LIGHTS }, () => ({
    light: new THREE.PointLight('#ffa552', 0, REACH, FADES),
    lamp: null as Glowing | null,
    strength: 0,
  }));

  constructor() {
    for (const { light } of this.slots) this.root.add(light);
    const { shadow } = this;
    if (!shadow) return;
    // Not of the paw that holds it
    shadow.camera.near = 0.2;
    skipSunOnly(shadow);
    shadow.normalBias = 0.02;
    shadow.radius = 4;
  }

  get lights(): readonly THREE.PointLight[] {
    return this.slots.map(({ light }) => light);
  }

  /** The only one there is. */
  get shadow() {
    return this.slots[0]?.light.shadow;
  }

  /** Sets how many lamps give light at once. */
  setCount(count: number) {
    this.used = count;
    this.slots.forEach((slot, i) => {
      slot.light.visible = i < count;
      if (i >= count) Object.assign(slot, { lamp: null, strength: 0 });
    });
  }

  setShadows(shadows: Settings['shadows']) {
    const first = this.slots[0];
    if (first) setLightShadows(first.light, shadows, SHADOW_PIXELS);
  }

  update(lamps: readonly Glowing[], eyes: THREE.Vector3, seconds: number, time: number) {
    const far = new Map(lamps.filter(({ glow }) => glow > 0).map((lamp) => [lamp, lamp.middle.distanceTo(eyes)]));
    const [closest, ...rest] = [...far.keys()]
      .sort((a, b) => (far.get(a) ?? 0) - (far.get(b) ?? 0))
      .slice(0, this.used);
    const [first, ...others] = this.slots.slice(0, this.used);
    if (!first) return;

    const kept = first.lamp && far.get(first.lamp);
    const stays = typeof kept === 'number' && closest && kept < (far.get(closest) ?? 0) + CLOSER;
    const shadowed = stays ? first.lamp : (closest ?? null);
    const lit = [closest, ...rest].filter((lamp) => lamp !== undefined && lamp !== shadowed) as Glowing[];
    this.shine(first, shadowed, seconds, time);
    const taken = new Set(others.map(({ lamp }) => lamp));
    const waiting = lit.filter((lamp) => !taken.has(lamp));
    for (const slot of others) {
      const wanted = slot.lamp && lit.includes(slot.lamp) ? slot.lamp : slot.lamp ? null : (waiting.shift() ?? null);
      this.shine(slot, wanted, seconds, time);
    }
    const { shadow } = first.light;
    shadow.autoUpdate = first.light.intensity > 0;
  }

  /** Goes over to the lamp that is wanted, once the light of the last one is out. */
  private shine(slot: (typeof this.slots)[number], wanted: Glowing | null, seconds: number, time: number) {
    const stays = slot.lamp === wanted && wanted !== null;
    slot.strength = THREE.MathUtils.clamp(slot.strength + (stays ? seconds : -seconds) / SWITCH, 0, 1);
    if (slot.strength === 0) slot.lamp = wanted;
    const { light, lamp, strength } = slot;
    if (lamp) light.position.copy(lamp.middle);
    const flicker = Math.sin(time * 10.3 + light.id) + Math.sin(time * 6.9 + light.id);
    light.intensity = (lamp?.glow ?? 0) * strength * (BRIGHTNESS.usual + flicker * BRIGHTNESS.flicker);
  }

  dispose() {
    for (const { light } of this.slots) light.dispose();
  }
}
