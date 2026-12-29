// bun tools/bakery/choose.ts "grass 2, wood 1 without take 4, birds now+1, landing 2" [FOLDER]
// Puts the sets that were chosen on the listening page into the game. The text is what the page copies: a kind, its set, or some of
// them with a + between, where `now` is what the game has, and the takes that are left out. With more than one set those are called
// `1.4`, the fourth one of set 1. FOLDER has the sets, as <kind>/<set>/<n>.ogg, and `sources.json` that says where they are from.
//
// They end up in own-sounds, where they take the place of the sound with the same name, and in made/sounds. Nothing else is made
// again. Every ground gets a landing of its own, which needs a few lines in the game as well: they are added if they aren't there.
// Afterwards: tests/mix.gd, tests/noises.gd, tests/sounds.gd and `python3 tools/check.py game tests`.
import { cp, mkdir, readdir, rm } from 'node:fs/promises';
import { SOUND_NAMES } from '../../../pawfire/apps/game/src/sound/recipes';
import { master } from './mastering';
import { snake, variantsOf, wavOf } from './sounds';

const ROOT = `${import.meta.dir}/../..`;
const OWN = `${import.meta.dir}/own-sounds`;
const OUT = `${ROOT}/build/sounds`;
const README = `${import.meta.dir}/recordings/README.md`;
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
/** How well what's from the game itself is kept, as the sets are. */
const QUALITY = 5;
const NOW = 'now';

/** What the page calls them, and what the game does. */
const KINDS: Record<string, string> = {
  grass: 'grass', dirt: 'dirt', sand: 'sand', 'wet sand': 'wet_sand', snow: 'snow', wood: 'wood', stone: 'stone', 'tent cloth': 'tent_floor',
  landing: 'landing', swimming: 'swim', 'rain on the tent': 'rain_on_tent', birds: 'bird', grasshoppers: 'grasshopper', 'storm surf': 'surf',
};
/** The takes of a landing are for these, one after the other, so many for each. */
const GROUNDS = ['grass', 'dirt', 'sand', 'wet_sand', 'snow', 'wood', 'stone', 'tent_floor'];
const TAKES = 4;

interface Choice { kind: string; sets: string[]; without: Set<string> }

function fail(why: string): never {
  console.error(why);
  process.exit(1);
}

function read(text: string): Choice[] {
  return text.split(/[,;\n]+/).map((one) => one.trim()).filter(Boolean).map((one) => {
    const [, name = '', sets = '', without = ''] = /^(.+?)\s+((?:now|\d+)(?:\s*\+\s*(?:now|\d+))*)(?:\s+without\s+takes?\s+(.+))?$/i.exec(one) ?? [];
    const kind = KINDS[name.toLowerCase()];
    if (!kind) fail(`"${one}" isn't understood. The kinds are: ${Object.keys(KINDS).join(', ')}`);
    const all = sets.toLowerCase().split(/\s*\+\s*/);
    const out = without.split(/\s*(?:and|&|\s)\s*/).filter(Boolean).map((take) => (take.includes('.') ? take : `${all[0]}.${take}`));
    return { kind, sets: all, without: new Set(out) };
  });
}

function run(command: string[]) {
  const { success, stdout, stderr } = Bun.spawnSync(command);
  if (!success) fail(`${stdout}${stderr}`);
  return `${stdout}${stderr}`;
}

const inOrder = async (folder: string) => (await readdir(folder)).filter((file) => /^\d+\.\w+$/.test(file)).sort((a, b) => parseInt(a) - parseInt(b)).map((file) => `${folder}/${file}`);

/** What the game has, as files: a set that was chosen before, or what Pawfire's recipe and mastering.ts make. */
async function now(kind: string, to: string) {
  await mkdir(to, { recursive: true });
  const before = await inOrder(`${OWN}/${kind}`).catch(() => []);
  for (const file of before) await cp(file, `${to}/${file.split('/').pop()}`);
  if (before.length) return inOrder(to);
  const name = SOUND_NAMES.find((one) => snake(one) === kind)!;
  const { rate, loops, isMade, all } = await variantsOf(name);
  for (const [i, ears] of master(name, all, rate, loops, isMade).entries()) {
    await Bun.write(`${to}/${i}.wav`, wavOf(ears, rate));
    run(['ffmpeg', '-v', 'error', '-y', '-i', `${to}/${i}.wav`, '-c:a', 'libvorbis', '-q:a', String(QUALITY), `${to}/${i}.ogg`]);
    await rm(`${to}/${i}.wav`);
  }
  return inOrder(to);
}

/** Changes a file, once. `done` is in it when that has happened before. */
async function change(file: string, done: string, from: RegExp, to: string) {
  const path = `${ROOT}/${file}`;
  const text = await Bun.file(path).text();
  if (text.includes(done)) return;
  if (!from.test(text)) return console.warn(`${file} looks different by now. By hand: ${to.trim()}`);
  await Bun.write(path, text.replace(from, to));
  console.log(`${file} changed`);
}

async function addLandings() {
  const names = GROUNDS.map((ground) => `landing_${ground}`);
  const list = names.map((name) => `&"${name}"`).join(', ');
  await change('game/sound/sound_recipes.gd', 'landing_grass =', /(\n\tlanding = (\{[^\n]*\}),\n)/, `$1${names.map((name) => `\t${name} = $2,\n`).join('')}`);
  await change('game/sound/sound_recipes.gd', '&"landing_grass"', /(\n\t&"steps": \[\n)/, `$1\t\t${list.replace('&"landing_snow"', '\n\t\t&"landing_snow"').replace(', \n', ',\n')},\n`);
  await change('tests/mix.gd', '&"landing_grass"', /&"jump", &"landing"\]/, `&"jump", &"landing"] + LANDINGS`);
  await change('tests/mix.gd', 'const LANDINGS', /\n# Variants of one sound are/, `\n# Every ground has one of its own\nconst LANDINGS: Array[StringName] = [\n\t${list.replace(', &"landing_snow"', ',\n\t&"landing_snow"')},\n]\n# Variants of one sound are`);
  await change('tests/noises.gd', '"landing_wet_sand 1.00", "puddle 1.00"', /"landing 1\.00", "puddle 1\.00"/, '"landing_wet_sand 1.00", "puddle 1.00"');
  await change('game/sound/noises.gd', '_landing_on(ground)', /Sounds\.play_at\(&"landing", at/, 'Sounds.play_at(_landing_on(ground), at');
  await change(
    'game/sound/noises.gd', 'func _landing_on', /\nfunc jump\(/,
    `\n# Every ground has one of its own, and below a puddle it's soft\nstatic func _landing_on(ground: StringName) -> StringName:\n\treturn StringName("landing_%s" % (&"wet_sand" if ground == &"puddle" else _of(ground, 0.0)))\n\nfunc jump(`,
  );
}

async function tell(choices: Choice[], folder: string) {
  const known: Record<string, { link: string; by: string; license: string }[]> = await Bun.file(`${folder}/sources.json`).json();
  const text = await Bun.file(README).text();
  const title = '\n## Chosen on the listening page\n';
  const [before = '', after = ''] = text.split(title);
  // Those of the same kind that were chosen before are gone, unless they are still a part of it
  const rows = after.split('\n').filter((row) => /^\| \w+ \|/.test(row) && !row.startsWith('| Sound ') && !choices.some(({ kind, sets }) => row.startsWith(`| ${kind} |`) && !sets.includes(NOW)));
  for (const { kind, sets } of choices)
    for (const set of sets) for (const { link, by, license } of known[`${kind}/${set}`] ?? []) rows.push(`| ${kind} | ${link}${by && ` by ${by}`} | ${license} |`);
  const table = ['| Sound | From | License |', '| --- | --- | --- |', ...new Set(rows)].join('\n');
  const now = `${before.trimEnd()}\n${title}\nIn tools/bakery/own-sounds, put there by tools/bakery/choose.ts, in place of the ones that Pawfire has by the same name.\n\n${table}\n`;
  await Bun.write(README, now);
  const made = Bun.file(`${ROOT}/made/sounds/README.md`);
  const all = await made.text();
  if (all.includes(text)) await Bun.write(made, all.replace(text, () => now));
  else console.warn('made/sounds/README.md is of another time: tools/bakery/sounds.ts writes it again');
}

const [text = '', folder = `${ROOT}/../listen/choose/sets`] = process.argv.slice(2);
const choices = read(text).filter(({ kind, sets, without }) => sets.some((set) => set !== NOW) || (without.size > 0 && fail(`Takes of the present ${kind} can't be left out`)));
if (!choices.length) fail('Nothing to change. What to put in: bun tools/bakery/choose.ts "grass 2, wood 1 without take 4"');

// All of it is looked at before anything changes
const temporary = `${ROOT}/build/chosen`;
await rm(temporary, { recursive: true, force: true });
const ready = new Map<string, string[]>();
for (const { kind, sets, without } of choices) {
  const files: string[] = [];
  if (kind === 'landing' && (sets.length > 1 || sets[0] === NOW)) fail('A landing is one set');
  for (const set of sets) {
    const all = set === NOW ? await now(kind, `${temporary}/${kind}`) : await inOrder(`${folder}/${kind}/${set}`).catch(() => fail(`There is no set ${set} of ${kind} in ${folder}`));
    files.push(...all.filter((_, i) => !without.has(`${set}.${i + 1}`)));
    if (kind !== 'landing') continue;
    GROUNDS.forEach((ground, i) => ready.set(`landing_${ground}`, all.filter((_, n) => Math.floor(n / TAKES) === i && !without.has(`${set}.${n + 1}`))));
  }
  if (kind !== 'landing') ready.set(kind, files);
}
for (const [name, files] of ready) if (!files.length) fail(`Nothing is left of ${name}`);

if (ready.has('landing_grass')) await addLandings();
await rm(OUT, { recursive: true, force: true });
for (const [name, files] of ready) {
  const fresh = `${OUT}/${name}`;
  await mkdir(fresh, { recursive: true });
  for (const [i, file] of files.entries()) await cp(file, `${fresh}/${i}.ogg`);
  await rm(`${OWN}/${name}`, { recursive: true, force: true });
  await cp(fresh, `${OWN}/${name}`, { recursive: true });
  console.log(`${name}: ${files.length}`);
}
await rm(temporary, { recursive: true, force: true });
// The next time all of them are made, these are not only added to those that Pawfire has by the same name
await change(
  'tools/bakery/sounds.ts', 'readdir(MORE)', /( +)await cp\(MORE, OUT, \{ recursive: true \}\);/,
  '$1for (const name of await readdir(MORE)) await rm(`${OUT}/${name}`, { recursive: true, force: true });\n$1await cp(MORE, OUT, { recursive: true });',
);
await change('tools/bakery/sounds.ts', 'mkdir, readdir, rm', /import \{ cp, mkdir, rm \} from/, 'import { cp, mkdir, readdir, rm } from');
await tell(choices, folder);
console.log(run([GODOT, '--headless', '--path', ROOT, '--script', 'tools/bakery/sounds.gd']).slice(-2000));
