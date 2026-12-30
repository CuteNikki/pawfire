// bun tools/release.ts: everything for a release at GitHub, from the programs that export.sh has made, in build/release: the downloads for
// the website, and the update for those who have the program already. PAWFIRE_KEY is the file with the key that signs it, whose
// other half is in boot/updates.gd. Without that key, nobody can make updates for programs that are out there, so keep a copy of it.
import { createPrivateKey, createPublicKey, sign } from 'node:crypto';
import { existsSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { resolve } from 'node:path';

import { needs } from './needs';

const ROOT = resolve(import.meta.dir, '..');
const OUT = `${ROOT}/build/release`;
const KEY = process.env.PAWFIRE_KEY ?? `${process.env.HOME}/.config/pawfire/update-key.pem`;
/** By how the program calls the system. The one for Macs has its game next to it, and is only there if export.sh could make it. */
const PROGRAMS = {
  linux: 'Pawfire.x86_64',
  windows: 'Pawfire.exe',
  macos: 'Pawfire.app/Contents/Resources/Pawfire.pck',
};
/** The end of a program that has its game with it: how long that is, and these letters. */
const MAGIC = 'GDPC';
const END = 12;

/** The game that's at the end of a program, or in a file of its own. */
async function gameIn(path: string) {
  const program = Bun.file(path);
  if (path.endsWith('.pck')) return program.bytes();
  const end = await program.slice(program.size - END).arrayBuffer();
  if (new TextDecoder().decode(end.slice(8)) !== MAGIC) throw new Error(`${path} has no game in it`);
  const length = Number(new DataView(end).getBigUint64(0, true));
  const game = await program.slice(program.size - END - length, program.size - END).bytes();
  if (new TextDecoder().decode(game.subarray(0, 4)) !== MAGIC) throw new Error(`The game in ${path} is somewhere else`);
  return game;
}
/** A text file that Godot has put into a game as it is: the exporter in addons/build-time writes these. */
function textIn(game: Uint8Array, pattern: RegExp) {
  const found = pattern.exec(Buffer.from(game).toString('latin1'))?.[1];
  if (!found) throw new Error(`Nothing like ${pattern} is in the game`);
  return found;
}

const key = createPrivateKey(await Bun.file(KEY).text());
const known = /-----BEGIN PUBLIC KEY-----[^"]*/.exec(await Bun.file(`${ROOT}/boot/updates.gd`).text())![0];
if (createPublicKey(key).export({ type: 'spki', format: 'pem' }).toString().trim() !== known.trim())
  throw new Error(`${KEY} isn't the one that programs know`);

rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });
const fits = await needs();
const files: Record<string, { file: string; size: number; hash: string }> = {};
const builds = new Set<string>();
for (const [system, name] of Object.entries(PROGRAMS)) {
  if (system === 'macos' && !existsSync(`${ROOT}/build/${system}/${name}`)) continue;
  const game = await gameIn(`${ROOT}/build/${system}/${name}`);
  builds.add(textIn(game, /(\d+) [0-9a-f]{7,}\+? \d{4}-\d\d-\d\d \d\d:\d\d/));
  if (!Buffer.from(game).includes(fits))
    throw new Error(`${system} was made with another engine or other settings: run export.sh again`);
  const file = `pawfire-${system}.pck`;
  await Bun.write(`${OUT}/${file}`, game);
  files[system] = { file, size: game.length, hash: new Bun.CryptoHasher('sha256').update(game).digest('hex') };
}
if (builds.size !== 1) throw new Error(`These are different builds: ${[...builds].join(', ')}`);
const list = Buffer.from(JSON.stringify({ build: Number([...builds][0]), needs: fits, files }));
await Bun.write(`${OUT}/update.txt`, `${sign('sha256', list, key).toString('base64')}\n${list}`);
if (!process.argv.includes('--update-only')) {
  const packed = Bun.spawnSync([`${ROOT}/tools/downloads.sh`, OUT], { stdout: 'inherit', stderr: 'inherit' });
  if (packed.exitCode) process.exit(packed.exitCode);
}
console.log(`Build ${[...builds][0]}:`, readdirSync(OUT).join(', '));
