// bun tools/compare/sounds.ts [name]: every sound as Godot plays it next to the one Pawfire makes or loads: how long and how loud it
// is, what's in it from low to high, and for those that go on whether their end fits their beginning. Ends with code 1 if one
// of them is off.
import { rm } from 'node:fs/promises';
import { RATE } from '../../../pawfire/apps/game/src/sound/dsp';
import { cook, filesOf, recipeOf, SOUND_NAMES } from '../../../pawfire/apps/game/src/sound/recipes';
import { PADDING } from '../../../pawfire/apps/game/src/sound/recordings';
import { decode, randomFor, snake, wavOf } from '../bakery/sounds';

const ROOT = `${import.meta.dir}/../..`;
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
/** What Godot mixes at. */
const HEARD = 48_000;
const SIZE = 2048;
/** Bands of half an octave, from here to where 32 kHz end. */
const BANDS = { from: 90, to: 13_000 };
/** How far off something may be: seconds, as Vorbis files end with a bit of silence that not everything plays, decibels all in all, and decibels in one band, next to how much of the sound
 * that band is, and how large the step from the end to the beginning is next to the largest one there is anyway. */
const MOST = { seconds: 0.025, loudness: 0.6, band: 2.2, seam: 1.1 };
/** Bands so many decibels below the loudest one are hidden by it. */
const HIDDEN = 35;

const db = (power: number) => 10 * Math.log10(Math.max(power, 1e-14));

function fft(re: Float64Array, im: Float64Array) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) {
      [re[i], re[j]] = [re[j]!, re[i]!];
      [im[i], im[j]] = [im[j]!, im[i]!];
    }
  }
  for (let length = 2; length <= n; length <<= 1) {
    const turn = (-2 * Math.PI) / length;
    for (let i = 0; i < n; i += length)
      for (let k = 0; k < length / 2; k++) {
        const [c, s] = [Math.cos(turn * k), Math.sin(turn * k)];
        const [a, b] = [i + k, i + k + length / 2];
        const [x, y] = [re[b]! * c - im[b]! * s, re[b]! * s + im[b]! * c];
        [re[b], im[b]] = [re[a]! - x, im[a]! - y];
        re[a]! += x;
        im[a]! += y;
      }
  }
}

/** How much of a sound is in each band. */
function bandsOf(samples: Float32Array) {
  const bands: { at: number; power: number }[] = [];
  for (let at = BANDS.from; at < BANDS.to; at *= Math.SQRT2) bands.push({ at, power: 0 });
  for (let from = -SIZE / 2; from < samples.length; from += SIZE / 2) {
    const [re, im] = [new Float64Array(SIZE), new Float64Array(SIZE)];
    for (let i = 0; i < SIZE; i++) re[i] = (samples[from + i] ?? 0) * Math.sin((Math.PI * i) / SIZE);
    fft(re, im);
    for (let k = 1; k < SIZE / 2; k++) {
      const one = bands[Math.floor(Math.log2((k * HEARD) / SIZE / BANDS.from) * 2)];
      if (one) one.power += re[k]! ** 2 + im[k]! ** 2;
    }
  }
  return bands;
}
/**
 * What Chrome plays of a sound with another rate than its own: it goes straight from one sample to the next, which takes some of
 * the highs away. Godot goes in a curve, which is somewhere between that and how it should be.
 */
function between(samples: Float32Array) {
  return Float32Array.from({ length: Math.ceil((samples.length * HEARD) / RATE) }, (_, i) => {
    const at = (i * RATE) / HEARD;
    const part = at % 1;
    return (samples[Math.floor(at)] ?? 0) * (1 - part) + (samples[Math.floor(at) + 1] ?? 0) * part;
  });
}
const powerOf = (samples: Float32Array) => samples.reduce((sum, one) => sum + one * one, 0);

if (import.meta.main) {
  await rm(`${ROOT}/build/heard`, { recursive: true, force: true });
  Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--script', 'tools/compare/sounds.gd']);
  let isFine = true;
  const worst = { seconds: 0, loudness: 0, band: 0, seam: 0 };
  for (const name of SOUND_NAMES) {
    if (process.argv[2] && process.argv[2] !== snake(name)) continue;
    const files = filesOf(name);
    const { loops = false, variants = 1 } = recipeOf(name);
    const off = { seconds: 0, loudness: 0, band: 0, at: 0, seam: 0 };
    for (let i = 0; i < (files?.length ?? variants); i++) {
      const file = files?.[i] ? new URL(files[i]).pathname : '';
      const cooked = files ? [] : cook(name, i, randomFor(name, i));
      if (!files) await Bun.write(`${ROOT}/build/heard/theirs.wav`, wavOf(cooked));
      const made = decode(file || `${ROOT}/build/heard/theirs.wav`, HEARD);
      const all = new Float32Array(await Bun.file(`${ROOT}/build/heard/${snake(name)}-${i}.f32`).arrayBuffer());
      const extra = loops ? Math.round(PADDING * HEARD) : 0;
      made.ears.forEach((samples, ear) => {
        const padding = files && loops ? extra : 0;
        const theirs = samples.slice(padding, samples.length - padding);
        const whole = all.filter((_, at) => at % 2 === ear);
        const mine = whole.slice(extra, whole.length - extra);
        off.seconds = Math.max(off.seconds, Math.abs(mine.length / HEARD - theirs.length / HEARD));
        off.loudness = Math.max(off.loudness, Math.abs(db(powerOf(mine)) - db(powerOf(theirs))));
        const [here, there] = [bandsOf(mine), bandsOf(theirs)];
        const played = cooked[ear] ? bandsOf(between(cooked[ear])) : there;
        const loudest = Math.max(...there.map(({ power }) => power));
        there.forEach(({ at, power }, band) => {
          if (db(power) < db(loudest) - HIDDEN) return;
          const [now, one, other] = [here, there, played].map((bands) => db(bands[band]!.power)) as [number, number, number];
          const apart = Math.max(0, now - Math.max(one, other), Math.min(one, other) - now);
          if (apart > off.band) [off.band, off.at] = [apart, at];
        });
        if (!loops) return;
        // Where it starts over is a step as any other: its last sample is followed by the one it goes on from
        const steps = whole.slice(1).map((one, at) => Math.abs(one - whole[at]!));
        const usual = steps.reduce((most, one) => Math.max(most, one), 0);
        off.seam = Math.max(off.seam, Math.abs(whole.at(-1)! - whole[extra * 2]!) / usual);
      });
    }
    const isOff = off.seconds > MOST.seconds || off.loudness > MOST.loudness || off.band > MOST.band || off.seam > MOST.seam;
    if (isOff) isFine = false;
    for (const key of ['seconds', 'loudness', 'band', 'seam'] as const) worst[key] = Math.max(worst[key], off[key]);
    const { seconds, loudness, band, at, seam } = off;
    console.log(`${isOff ? 'OFF ' : 'fine'} ${snake(name).padEnd(15)} ${(seconds * 1000).toFixed(1)} ms, ${loudness.toFixed(2)} dB, ${band.toFixed(2)} dB at ${at.toFixed(0)} Hz${loops ? `, starts over with ${seam.toFixed(1)} of its largest step` : ''}`);
  }
  console.log('at the most:', worst);
  process.exit(isFine ? 0 : 1);
}
