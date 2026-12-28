// What tools/play.ts and tools/pair.ts play with: the game as browsers get it, but with the tests, and what goes wrong while it's made.
// With --release, it's as quick as the real one. With --later, what browsers get once the game runs (game/net/later.gd) really comes
// later, as it does for players, and isn't there from the beginning.
import { mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { buildShaders } from './shaders/build';

const ROOT = resolve(import.meta.dir, '..');
const GODOT = `${process.env.HOME}/.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64`;
const has = (flag: string) => process.argv.includes(flag);

/** Into that folder, or only the page's own files with --no-export. */
export async function exportGame(to: string) {
  mkdirSync(to, { recursive: true });
  if (!has('--no-export')) {
    const run = (...args: string[]) => {
      const { stdout, stderr } = Bun.spawnSync([GODOT, '--headless', '--path', ROOT, ...args]);
      return `${stdout}${stderr}`.split('\n').filter((line) => /error|fail/i.test(line) && !/leaked/i.test(line));
    };
    const preset = has('--later') ? 'Web with tests, later packs' : 'Web with tests';
    const problems = [...run(has('--release') ? '--export-release' : '--export-debug', preset, `${to}/index.html`), ...run('--script', 'tools/pack.gd', '--', to)];
    if (problems.length) console.log([...new Set(problems)].slice(0, 40).join('\n'));
  }
  await buildShaders(to);
}
