import * as THREE from 'three';

import { changeShader } from './scatter';

const { MathUtils } = THREE;

/** What the light looks like at a time of day. */
interface Mood {
  hour: number;
  /** The sky straight up, further down and at the horizon, which is also what the distance fades to. */
  top: string;
  middle: string;
  horizon: string;
  /** The sun, or the moon at night: its color and how bright it is. It has to be 0 where one takes over from the other. */
  sun: string;
  sunlight: number;
  /** What comes from the sky and off the ground, and gets everywhere. */
  above: string;
  below: string;
  air: number;
  /** What's left of colors that no light falls on in the game, such as clouds and the sea. */
  tint: string;
  /** From 0 by day to 1 at night. */
  dark: number;
}

const DAY = {
  top: '#79b8d9',
  middle: '#c4e0dc',
  horizon: '#fde3bf',
  sun: '#ffe6bf',
  sunlight: 2.5,
  above: '#cfe6f5',
  below: '#c9b48a',
  air: 1.65,
  tint: '#ffffff',
  dark: 0,
};
const NIGHT = {
  top: '#080d28',
  middle: '#121d47',
  horizon: '#283965',
  sun: '#a9c4ff',
  sunlight: 0.62,
  above: '#6f8be0',
  below: '#343a62',
  air: 0.62,
  tint: '#34436f',
  dark: 1,
};
/** When the sun rises and sets, and the moon. */
const SUN = { rises: 5.2, sets: 20.6, highest: 0.88, middle: 0.8 };
const MOON = { rises: SUN.sets, sets: SUN.rises, highest: 0.8, middle: 0.5 };

const MOODS: readonly Mood[] = [
  { hour: 4, ...NIGHT },
  {
    hour: SUN.rises,
    top: '#43589a',
    middle: '#a78fb8',
    horizon: '#f3ab92',
    sun: '#ffb38a',
    sunlight: 0,
    above: '#a4a8dc',
    below: '#83707c',
    air: 1.25,
    tint: '#a896b8',
    dark: 0.55,
  },
  {
    hour: 6.6,
    top: '#6fa6d2',
    middle: '#ecd2c0',
    horizon: '#ffc798',
    sun: '#ffc28c',
    sunlight: 1.9,
    above: '#ccd4f0',
    below: '#c2a688',
    air: 1.45,
    tint: '#f6dccb',
    dark: 0,
  },
  { hour: 8.5, ...DAY },
  { hour: 16.5, ...DAY },
  {
    hour: 18.8,
    top: '#6c9fcb',
    middle: '#f2cfaa',
    horizon: '#ffb978',
    sun: '#ffb670',
    sunlight: 2.2,
    above: '#d3d0ea',
    below: '#c69f78',
    air: 1.45,
    tint: '#ffe0c2',
    dark: 0,
  },
  {
    hour: 20,
    top: '#4c5f9e',
    middle: '#cb8598',
    horizon: '#ff9c70',
    sun: '#ff9458',
    sunlight: 1.1,
    above: '#aba3d6',
    below: '#927070',
    air: 1.3,
    tint: '#d3a4aa',
    dark: 0.3,
  },
  {
    hour: SUN.sets,
    top: '#34437f',
    middle: '#8d6b9b',
    horizon: '#d98080',
    sun: '#ff9458',
    sunlight: 0,
    above: '#9596d6',
    below: '#6f6076',
    air: 1.2,
    tint: '#9a86aa',
    dark: 0.6,
  },
  { hour: 21.8, ...NIGHT },
];

const COLORS = ['top', 'middle', 'horizon', 'sun', 'above', 'below', 'tint'] as const;
const AMOUNTS = ['sunlight', 'air', 'dark'] as const;
/** How far along the horizon the sun and the moon go while they're up, in radians. */
const SWEEP = 2.7;
/** They sink this deep below the horizon, in radians, soon after they've set. */
const BELOW = 0.35;
/** Light never comes in lower than this, in radians, as shadows would never end. */
const LOWEST = 0.24;
/** What lightning turns the light into, and how much of it. */
export const FLASH = { color: new THREE.Color('#dfe6ff'), share: 0.75 };
/** How quickly it changes to another time that someone has set, as a share of the rest of the way per second. */
const EASE = 2.2;

const HOURS = 24;
const after = (hour: number, start: number) => (hour - start + HOURS) % HOURS;

/** The way to the sun or the moon. */
function wayTo(body: typeof SUN, hour: number, lowest = -Infinity) {
  const up = after(body.sets, body.rises);
  // From 0 as it rises to 1 as it sets, and a little below or beyond for the rest
  let part = after(hour, body.rises) / up;
  const down = (HOURS - up) / up;
  if (part > 1 + down / 2) part -= 1 + down;
  const height = part < 0 || part > 1 ? -BELOW * Math.min(1, Math.max(-part, part - 1) * 12) : 0;
  const altitude = Math.max(lowest, height || Math.sin(part * Math.PI) * body.highest);
  const around = body.middle + (MathUtils.clamp(part, 0, 1) - 0.5) * SWEEP;
  return new THREE.Vector3(
    Math.sin(around) * Math.cos(altitude),
    Math.sin(altitude),
    Math.cos(around) * Math.cos(altitude),
  );
}

type Light = Record<(typeof COLORS)[number], THREE.Color> & Record<(typeof AMOUNTS)[number], number>;

/** All of the light at a time of day. */
export function lightAt(hour: number): Light {
  const next = MOODS.findIndex((mood) => mood.hour > hour);
  const to = MOODS[next] ?? (MOODS[0] as Mood);
  const from = MOODS.at(next < 0 ? -1 : next - 1) as Mood;
  const part = MathUtils.smoothstep(after(hour, from.hour) / after(to.hour, from.hour), 0, 1);
  return {
    ...Object.fromEntries(COLORS.map((key) => [key, new THREE.Color(from[key]).lerp(new THREE.Color(to[key]), part)])),
    ...Object.fromEntries(AMOUNTS.map((key) => [key, MathUtils.lerp(from[key], to[key], part)])),
  } as Light;
}

/** Clouds take the color out of the sky, and light away: `overcast` is how much of it they cover, `gloom` how dark they are. */
function cover(light: Light, overcast: number, gloom: number) {
  if (overcast < 0.001) return light;
  const [grey, shade] = [new THREE.Color(), 1 - gloom * 0.6];
  for (const [key, bright] of [
    ['top', 1.05],
    ['middle', 0.95],
    ['horizon', 0.9],
    ['above', 0.95],
    ['below', 0.8],
    ['tint', 0.9],
  ] as const) {
    const { r, g, b } = light[key];
    const level = (r * 0.25 + g * 0.55 + b * 0.2) * bright * shade;
    light[key].lerp(
      grey.setRGB(level * 0.92, level, level * 1.12, THREE.ColorManagement.workingColorSpace),
      overcast * 0.85,
    );
  }
  light.sunlight *= 1 - overcast * (0.55 + gloom * 0.3);
  return light;
}

/** What's left of the colors that no light falls on, for the shaders that draw them. */
const tint = { value: new THREE.Color('#ffffff') };

/** What still water shows of the sky. */
const mirror = { value: new THREE.Color('#ffffff') };
/** How much of the sky is covered, for the sea. */
const overcast = { value: 0 };

/** Darkens a plain color along with the day. */
export const tinted = <Material extends THREE.MeshBasicMaterial>(material: Material) =>
  changeShader(material, 'daylight', (shader) => {
    shader.uniforms.daylight = tint;
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', '#include <common>\nuniform vec3 daylight;')
      .replace('#include <opaque_fragment>', 'outgoingLight *= daylight;\n#include <opaque_fragment>');
  });

/** The light as it is now, which follows the time of day. */
export class Daylight {
  /** For shaders that take care of it themselves. */
  static readonly tint = tint;
  static readonly mirror = mirror;
  static readonly overcast = overcast;
  readonly light = lightAt(12);
  /** Where the sun and the moon are, and where the light comes from. */
  readonly sun = new THREE.Vector3(0, 1, 0);
  readonly moon = new THREE.Vector3(0, 1, 0);
  readonly source = new THREE.Vector3(0, 1, 0);
  private started = false;

  /** `sky` is how much of it is covered, how dark that makes it, and how much lightning lights it up. */
  update(hour: number, seconds: number, sky = { overcast: 0, gloom: 0, flash: 0 }) {
    const { light } = this;
    const ease = this.started ? 1 - Math.exp(-EASE * seconds) : 1;
    this.started = true;
    const now = cover(lightAt(hour), sky.overcast, sky.gloom);
    for (const key of COLORS) light[key].lerp(now[key], ease);
    for (const key of AMOUNTS) light[key] = MathUtils.lerp(light[key], now[key], ease);
    const isDay = after(hour, SUN.rises) < after(SUN.sets, SUN.rises);
    for (const [body, way] of [
      [this.sun, wayTo(SUN, hour)],
      [this.moon, wayTo(MOON, hour)],
      [this.source, wayTo(isDay ? SUN : MOON, hour, LOWEST)],
    ] as const) {
      body.lerp(way, ease);
      // Halfway between two opposite ways there's none
      if (body.lengthSq() < 0.01) body.copy(way);
      body.normalize();
    }
    tint.value.copy(light.tint).lerp(FLASH.color, sky.flash * FLASH.share);
    mirror.value
      .copy(light.middle)
      .lerp(light.horizon, 0.4)
      .lerp(FLASH.color, sky.flash * FLASH.share);
    overcast.value = sky.overcast;
  }
}
