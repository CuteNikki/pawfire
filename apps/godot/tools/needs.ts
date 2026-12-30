// bun tools/needs.ts: a short text that's another one whenever the program itself has to be: the engine, the project's settings, which
// Godot only reads from the program's own file, and the plugin. Updates that don't have the same one don't fit: boot/updates.gd.
// The plugin's files for Macs don't count, as they come and go without the others: a new one changes those for all systems.
import { resolve } from 'node:path';

import { GODOT } from './godot';

const ROOT = resolve(import.meta.dir, '..');

export async function needs() {
  const all = new Bun.CryptoHasher('sha256').update(
    Bun.spawnSync([GODOT, '--headless', '--version']).stdout.toString().trim(),
  );
  const files = [...new Bun.Glob('addons/godot-livekit/**/*').scanSync(ROOT)]
    .filter((name) => !/\.(uid|dylib)$/.test(name))
    .toSorted();
  for (const name of ['project.godot', ...files]) all.update(name).update(await Bun.file(`${ROOT}/${name}`).bytes());
  return all.digest('hex').slice(0, 16);
}

if (import.meta.main) console.log(await needs());
