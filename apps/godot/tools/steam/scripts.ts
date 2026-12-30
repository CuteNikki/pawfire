// bun tools/steam/scripts.ts [--preview]: writes what steamcmd goes by to upload both systems, into build/steam/scripts. The numbers come
// from app.json. See README.md.
import { existsSync, mkdirSync, rmSync } from 'node:fs';
import { resolve } from 'node:path';

import about from './app.json';

/** Steam's own app for trying things, which belongs to nobody here. */
const TEST_APP = 480;
/** What each system's folder has to have before it's worth uploading. */
const PROGRAMS = { windows: 'Pawfire.exe', linux: 'Pawfire.x86_64' };
const BUILD = resolve(import.meta.dir, '../../build/steam');
const OUT = `${BUILD}/scripts`;

type Value = string | { [key: string]: Value };
const written = (value: Value, depth = 0): string => {
  const edge = '\t'.repeat(depth);
  if (typeof value === 'string') return `"${value.replace(/["\\\n]/g, ' ')}"`;
  const lines = Object.entries(value).map(
    ([key, one]) => `${edge}\t"${key}"${typeof one === 'string' ? '\t' : `\n${edge}\t`}${written(one, depth + 1)}\n`,
  );
  return `{\n${lines.join('')}${edge}}`;
};
const write = (file: string, name: string, value: Value) =>
  Bun.write(`${OUT}/${file}`, `"${name}"\n${written(value)}\n`);

const problems: string[] = [];
const isNumber = (value: unknown) => Number.isInteger(value) && (value as number) > 0;
if (!isNumber(about.app) || about.app === TEST_APP)
  problems.push('"app" in tools/steam/app.json has to be the App ID from Steamworks');
for (const [system, program] of Object.entries(PROGRAMS) as [keyof typeof PROGRAMS, string][]) {
  if (!isNumber(about.depots[system]))
    problems.push(`"${system}" in tools/steam/app.json has to be the ID of its depot from Steamworks`);
  if (!existsSync(`${BUILD}/${system}/${program}`))
    problems.push(`build/steam/${system} is missing: run ./export-steam.sh`);
}
if (about.depots.windows === about.depots.linux && isNumber(about.depots.linux))
  problems.push('Both systems have the same depot in tools/steam/app.json');
if (problems.length) {
  console.error(problems.join('\n'));
  process.exit(1);
}

rmSync(OUT, { recursive: true, force: true });
mkdirSync(`${OUT}/output`, { recursive: true });
const git = (...args: string[]) =>
  Bun.spawnSync(['git', ...args], { cwd: import.meta.dir })
    .stdout.toString()
    .trim();
for (const system of Object.keys(PROGRAMS) as (keyof typeof PROGRAMS)[]) {
  await write(`${system}.vdf`, 'DepotBuild', {
    DepotID: String(about.depots[system]),
    ContentRoot: `${BUILD}/${system}`,
    FileMapping: { LocalPath: '*', DepotPath: '.', Recursive: '1' },
  });
}
await write('app.vdf', 'AppBuild', {
  AppID: String(about.app),
  Desc: `Build ${git('rev-list', '--count', 'HEAD')} (${git('describe', '--always', '--dirty=+', '--exclude=*')})`,
  Preview: process.argv.includes('--preview') ? '1' : '0',
  // Nobody gets it by itself: that's picked in Steamworks
  SetLive: '',
  ContentRoot: BUILD,
  BuildOutput: `${OUT}/output`,
  Depots: { [about.depots.windows]: `${OUT}/windows.vdf`, [about.depots.linux]: `${OUT}/linux.vdf` },
});
console.log(`${OUT}/app.vdf`);
