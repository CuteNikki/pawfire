// bun tools/shaders/proven.ts: whether this very state of the game went through the whole benchmark without a shader that nobody knew
// of: prove.ts. export.sh asks that before anyone gets to play it.
import { resolve } from 'node:path';

const ROOT = resolve(import.meta.dir, '../..');
const git = (...args: string[]) =>
  Bun.spawnSync(['git', '-C', ROOT, ...args])
    .stdout.toString()
    .trim();
/** Next to the history, which all copies share. */
export const PROVEN = resolve(ROOT, git('rev-parse', '--git-common-dir'), 'pawfire/proven');
/** What the game in a browser is made from. */
const PARTS = [
  'game',
  'made',
  'addons',
  'project.godot',
  'export_presets.cfg',
  'start.gd',
  'start.tscn',
  'tools/page',
  'tools/shaders',
];

/** Another text whenever any of that changes, or nothing if some of it isn't committed. */
export function stateOf() {
  if (git('status', '--porcelain', '--', ...PARTS)) return '';
  return new Bun.CryptoHasher('sha256')
    .update(git('ls-tree', 'HEAD', '--', ...PARTS))
    .digest('hex')
    .slice(0, 16);
}

if (import.meta.main) {
  const [state, file] = [stateOf(), Bun.file(PROVEN)];
  if (!state || !((await file.exists()) && (await file.text()).split('\n').includes(state))) {
    console.log(`
  STOPPED: nobody knows whether this version freezes, as it hasn't been through the whole benchmark. That takes about 5 minutes:
  bun tools/play.ts tools/shaders/prove.ts --release
  To export it anyway, only for trying something: UNPROVEN=1 ./export.sh
`);
    process.exit(1);
  }
}
