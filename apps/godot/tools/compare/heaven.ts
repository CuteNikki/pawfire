// bun tools/compare/heaven.ts: what Pawfire's own code makes of the sky at all hours and in every kind of weather, for
// tests/heaven.gd to compare with. Writes tests/expected/heaven.json.
import * as THREE from '../../../pawfire/apps/game/node_modules/three';
import { WEATHERS, type Weather } from '../../../pawfire/packages/shared/src/index';
import { Daylight } from '../../../pawfire/apps/game/src/game/daylight';
import { Sky } from '../../../pawfire/apps/game/src/game/sky';
import { WeatherNow } from '../../../pawfire/apps/game/src/game/weather';

const PER_HOUR = 4;
/** How high up the camera is, in metres. */
const HEIGHTS = [3, 60, 200];
const round = (value: number) => Math.round(value * 1e6) / 1e6;
const rgb = ({ r, g, b }: THREE.Color) => [r, g, b].map(round);
const xyz = ({ x, y, z }: THREE.Vector3) => [x, y, z].map(round);
const lightning = (ago: number, far = 0.5) => ({ ago, turn: 1, far, shape: 7 });
const calm = { hidden: false, lies: 0, turning: false };

/** Everything the light and the haze are made of. */
function look(sky: any) {
  const { sun, air, fog, daylight, islands } = sky;
  return {
    sun: rgb(sun.color.clone().multiplyScalar(sun.intensity / Math.PI)),
    way: xyz(daylight.source),
    above: rgb(air.color.clone().multiplyScalar(air.intensity / Math.PI)),
    below: rgb(air.groundColor.clone().multiplyScalar(air.intensity / Math.PI)),
    fog: rgb(fog.color),
    near: round(fog.near),
    far: round(fog.far),
    dark: round(sky.dark),
    top: rgb(daylight.light.top),
    middle: rgb(daylight.light.middle),
    horizon: rgb(daylight.light.horizon),
    glow: rgb(daylight.light.sun),
    to_sun: xyz(daylight.sun),
    to_moon: xyz(daylight.moon),
    tint: rgb(Daylight.tint.value),
    mirror: rgb(Daylight.mirror.value),
    islands: rgb(islands.material.color),
  };
}
const player = new THREE.Vector3();
const moments = [];
for (const weather of WEATHERS) {
  for (let i = 0; i < 24 * PER_HOUR; i++) {
    const hour = i / PER_HOUR;
    const height = HEIGHTS[i % HEIGHTS.length]!;
    const flash = weather === 'storm' && i % 2 ? lightning((i * 37) % 600) : null;
    const now = new WeatherNow();
    now.update(weather, 0, flash, calm);
    const sky = new Sky();
    sky.hour = hour;
    Object.assign(sky.weather, { overcast: now.now.overcast, gloom: now.now.gloom, haze: now.now.haze, bolt: now.bolt, flash: now.flash });
    sky.update(0, player, new THREE.Vector3(0, height, 0));
    moments.push({ weather, hour, height, ago: flash?.ago ?? -1, ...look(sky) });
  }
}

// From one kind of weather and time to the next, over some seconds
const steps = [];
const sky = new Sky() as any;
const now = new WeatherNow();
const STEP = 0.1;
const CHANGES: [Weather, number, boolean][] = [['clear', 12, false], ['storm', 19, false], ['snow', 1, true], ['clear', 23, false]];
sky.aurora = 'clear';
for (const [weather, hour, lies] of CHANGES) {
  for (let i = 0; i < 40; i++) {
    const flash = lightning(i * 50, 0.3);
    now.update(weather, STEP, flash, { hidden: false, lies: lies ? 0.92 : 0, turning: lies && i < 10 });
    sky.hour = hour;
    Object.assign(sky.weather, { overcast: now.now.overcast, gloom: now.now.gloom, haze: now.now.haze, bolt: now.bolt, flash: now.flash });
    sky.update(STEP, player, new THREE.Vector3(0, 3, 0));
    if (i % 5 === 4) steps.push({ weather, hour, lies, i, ...look(sky), aurora: round(sky.lights.strength), now: Object.values(now.now).map(round), settled: Object.values(now.settled).map(round), bolt: round(now.bolt), flash: round(now.flash) });
  }
}
const lines = (all: object[]) => `[\n${all.map((one) => JSON.stringify(one)).join(',\n')}\n]`;
await Bun.write(`${import.meta.dir}/../../tests/expected/heaven.json`, `{ "moments": ${lines(moments)},\n"steps": ${lines(steps)} }\n`);
console.log(moments.length, 'moments', steps.length, 'steps');
