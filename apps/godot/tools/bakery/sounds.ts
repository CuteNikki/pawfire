// bun tools/bakery/sounds.ts: every sound Pawfire makes with code, worked out once by that code, and its recordings. Those that
// Godot can't play, as they are Opus, become Vorbis.
// All of them go through mastering.ts, so that they sound as if they were in the same place.
// They end up in build/sounds, one folder for each sound, and tools/bakery/sounds.gd makes made/sounds out of them. Run it again
// after Pawfire's recipes or recordings changed: the same sounds come out as long as they didn't.
import { cp, mkdir, readdir, rm } from 'node:fs/promises';
import { basename } from 'node:path';

import { createRandom } from '../../../../packages/shared/src';
import { GODOT } from '../godot';
import { master } from './mastering';
import { goAround, RATE, type Samples } from './original/sound/dsp';
import { cook, filesOf, recipeOf, SOUND_NAMES, type SoundName } from './original/sound/recipes';
import { PADDING } from './original/sound/recordings';

const ROOT = `${import.meta.dir}/../..`;
const OUT = `${ROOT}/build/sounds`;
const RECORDINGS = `${import.meta.dir}/original/sound/recordings`;
/** Those that Pawfire has another one of, by the same names. */
const OWN = `${import.meta.dir}/recordings`;
/** Those that Pawfire has none of. They are as loud as their level in `SoundRecipes` needs them already. */
const MORE = `${import.meta.dir}/own-sounds`;
/** Steps in puddles, walking and running, and in water that's deeper: which of the sets in `puddles` each of them is from. They
 *  are finished as well. */
const STEPS_IN_WATER: Record<string, string> = { splat: 'paws', splat_hard: 'paws', wade: 'lake' };
const SETS = `${import.meta.dir}/puddles`;
/** How well what's too long for QOA is kept, from -1 to 10. */
const QUALITY = 2;
/** Phones have to load, unpack and remember all of it, so what goes on starts over a bit sooner than in Pawfire. In seconds. */
const LONGEST_LOOP = 16;
const OVERLAP = 1;
/** For the same reason there are fewer of the longest ones. */
export const FEWER: Record<string, number> = { thunder: 5, strike: 4 };
/** Shorter ones, all variants of a sound together, are smaller and quicker to load as QOA. In seconds. */
const LONG = 5;

export const snake = (name: string) => name.replace(/[A-Z]/g, (letter) => `_${letter.toLowerCase()}`);
/** Always the same ones, and others for each sound. */
export const randomFor = (name: string, variant: number) =>
  createRandom(SOUND_NAMES.findIndex((one) => one === name) * 100 + variant + 1);

/** The ears of a sound in turns, as whole numbers. */
export function wavOf(ears: readonly Samples[], rate = RATE) {
  const [count, length] = [ears.length, ears[0]?.length ?? 0];
  const bytes = new DataView(new ArrayBuffer(44 + length * count * 2));
  const text = (at: number, word: string) =>
    [...word].forEach((letter, i) => bytes.setUint8(at + i, letter.charCodeAt(0)));
  text(0, 'RIFF');
  bytes.setUint32(4, bytes.byteLength - 8, true);
  text(8, 'WAVEfmt ');
  bytes.setUint32(16, 16, true);
  bytes.setUint16(20, 1, true);
  bytes.setUint16(22, count, true);
  bytes.setUint32(24, rate, true);
  bytes.setUint32(28, rate * count * 2, true);
  bytes.setUint16(32, count * 2, true);
  bytes.setUint16(34, 16, true);
  text(36, 'data');
  bytes.setUint32(40, length * count * 2, true);
  for (let i = 0; i < length; i++)
    ears.forEach((samples, ear) =>
      bytes.setInt16(44 + (i * count + ear) * 2, Math.round(Math.min(1, Math.max(-1, samples[i] ?? 0)) * 32767), true),
    );
  return bytes.buffer;
}

/** With a bit more of itself at both ends, as the recordings have, so that where it starts over is nowhere near an end. */
function padded(samples: Samples, rate = RATE): Samples {
  const more = Math.round(PADDING * rate);
  const longer = new Float32Array(samples.length + more * 2);
  longer.set(samples.subarray(-more));
  longer.set(samples, more);
  longer.set(samples.subarray(0, more), more + samples.length);
  return longer;
}

function run(command: string[]) {
  const done = Bun.spawnSync(command, { maxBuffer: 1 << 28 });
  if (!done.success) throw new Error(done.stderr.toString());
  return done.stdout;
}

/** What comes out of a file, for each ear. */
export function decode(file: string, rateWanted?: number) {
  const says = run([
    'ffprobe',
    '-v',
    'error',
    '-show_entries',
    'stream=codec_name,sample_rate,channels',
    '-of',
    'csv=p=0',
    file,
  ]);
  const [codec = '', rate, count] = says.toString().trim().split(',');
  const raw = run([
    'ffmpeg',
    '-v',
    'error',
    '-i',
    file,
    ...(rateWanted ? ['-ar', String(rateWanted)] : []),
    '-f',
    'f32le',
    '-c:a',
    'pcm_f32le',
    '-',
  ]);
  const all = new Float32Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.byteLength) as ArrayBuffer);
  const ears = Array.from({ length: Number(count) }, (_, ear) => all.filter((_, i) => i % Number(count) === ear));
  return { codec, rate: rateWanted ?? Number(rate), ears };
}

/** Makes a file smaller, which has to be a .wav. */
async function encode(wav: string) {
  const exact = ['-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact'];
  run([
    'ffmpeg',
    '-v',
    'error',
    '-y',
    '-i',
    wav,
    '-c:a',
    'libvorbis',
    '-q:a',
    String(QUALITY),
    ...exact,
    wav.replace('.wav', '.ogg'),
  ]);
  await rm(wav);
}

/** What's between the ends of a recording that goes on, which aren't exact in Opus, and not more than there should be. */
export function cutLoop(ear: Samples, rate: number) {
  const extra = Math.round(PADDING * rate);
  const inner = ear.slice(extra, -extra);
  if (inner.length <= LONGEST_LOOP * rate) return inner;
  return goAround(inner.slice(0, (LONGEST_LOOP + OVERLAP) * rate), (OVERLAP * rate) / RATE);
}

/** The recording that Godot has of its own, or else that of Pawfire. */
export async function fileOf(url: string) {
  const own = `${OWN}/${basename(url)}`;
  return (await Bun.file(own).exists()) ? own : new URL(url).pathname;
}

/** All variants of a sound as they come out of its recipe, for each ear, with nothing added at the ends of those that go on. */
export async function variantsOf(name: SoundName) {
  const files = filesOf(name);
  const { variants = 1, loops = false } = recipeOf(name);
  if (!files)
    return {
      rate: RATE,
      loops,
      isMade: true,
      all: Array.from({ length: variants }, (_, i) => cook(name, i, randomFor(name, i))),
    };
  const read = [];
  for (const file of files.slice(0, FEWER[name])) read.push(decode(await fileOf(file)));
  const rate = read[0]!.rate;
  return {
    rate,
    loops,
    isMade: false,
    all: read.map(({ ears }) => (loops ? ears.map((ear) => cutLoop(ear, rate)) : ears)),
  };
}

if (import.meta.main) {
  await rm(OUT, { recursive: true, force: true });
  await rm(`${ROOT}/made/sounds`, { recursive: true, force: true });
  await mkdir(`${ROOT}/made/sounds/later`, { recursive: true });
  for (const name of SOUND_NAMES) {
    const folder = `${OUT}/${snake(name)}`;
    await mkdir(folder, { recursive: true });
    const { rate, loops, isMade, all } = await variantsOf(name);
    const done = master(name, all, rate, loops, isMade);
    const seconds = done.reduce((sum, [ear]) => sum + (ear?.length ?? 0) / rate, 0);
    for (const [i, ears] of done.entries()) {
      const wav = `${folder}/${i}.wav`;
      await Bun.write(wav, wavOf(loops ? ears.map((ear) => padded(ear, rate)) : ears, rate));
      if (loops || !isMade || seconds >= LONG) await encode(wav);
    }
  }
  // Those that only this version has
  for (const name of await readdir(MORE)) await rm(`${OUT}/${name}`, { recursive: true, force: true });
  await cp(MORE, OUT, { recursive: true });
  for (const [name, set] of Object.entries(STEPS_IN_WATER)) {
    await rm(`${OUT}/${name}`, { recursive: true, force: true });
    await cp(`${SETS}/${set}/${name}`, `${OUT}/${name}`, { recursive: true });
  }
  // Where they are from has to stay with them
  await Bun.write(
    `${ROOT}/made/sounds/README.md`,
    `${await Bun.file(`${RECORDINGS}/README.md`).text()}${await Bun.file(`${OWN}/README.md`).text()}\n${await Bun.file(`${SETS}/README.md`).text()}`,
  );
  const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, '--script', 'tools/bakery/sounds.gd']);
  console.log(`${stdout}${stderr}`.slice(0, 6000));
}
