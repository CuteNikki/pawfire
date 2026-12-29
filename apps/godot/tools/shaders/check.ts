// bun tools/shaders/check.ts: says whether made/shaders.bin was recorded from the shaders there are now. export.sh asks that at its end,
// as an outdated recording has browsers compile much for nothing, and what they need only once it's seen.
import { Glob } from 'bun';
import { resolve } from 'node:path';

const ROOT = resolve(import.meta.dir, '../..');
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
export const RECORDING = `${ROOT}/made/shaders.bin`;
/** What says which looks are recorded, and what of them is kept. */
const RECORDER = ['tools/shaders/record.ts', 'tools/shaders/never.ts', 'tools/shaders/kind.ts', 'tools/shaders/benchmark.ts'];

/** Without comments and empty space, which change nothing about a shader. */
const bare = (text: string) =>
  text
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/(^|\s)\/\/.*$/gm, '')
    .replace(/\s+/g, ' ')
    .trim();

/** Another text whenever something changes that shaders are made from. */
export async function sourceOf(root = ROOT) {
  const hasher = new Bun.CryptoHasher('sha256');
  const shaders = [...new Glob('game/**/*.{gdshader,gdshaderinc}').scanSync(root)].sort();
  for (const path of [...shaders, ...RECORDER]) hasher.update(`${path}\n${bare(await Bun.file(`${root}/${path}`).text())}\n`);
  const project = await Bun.file(`${root}/project.godot`).text();
  hasher.update(/^\[rendering\]$[\s\S]*?(?=^\[|$(?![\s\S]))/m.exec(project)?.[0].trim() ?? '');
  hasher.update(Bun.spawnSync([GODOT, '--version']).stdout.toString().trim());
  return hasher.digest('hex').slice(0, 16);
}

export async function isUpToDate(recording = RECORDING) {
  const { from } = JSON.parse(new TextDecoder().decode(Bun.gunzipSync(await Bun.file(recording).bytes())));
  return from === (await sourceOf());
}

if (import.meta.main && !(await isUpToDate())) {
  console.log(`
  ATTENTION: made/shaders.bin is older than the shaders, so the game starts slower than it could and hitches while someone plays.
  Record again, which takes about 15 minutes, and export after that:
  bun tools/play.ts tools/shaders/record.ts --release --cold
`);
  process.exit(1);
}
