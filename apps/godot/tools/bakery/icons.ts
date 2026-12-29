// bun tools/bakery/icons.ts: the icons that Pawfire's interface uses (lucide's) and its logos, as SVGs in made/ui/icons.gd
import { Glob } from 'bun';

const GAME = `${import.meta.dir}/../../../pawfire/apps/game`;
const kebab = (name: string) => name.replace(/([a-z])([A-Z0-9])/g, '$1-$2').replace(/([0-9])([A-Z])/g, '$1-$2').toLowerCase();
// And those that only this one needs, for what a page can't do
const names = new Set<string>(['Power', 'ChevronsDown', 'Coins', 'Pointer']);
for (const file of new Glob('src/**/*.{ts,tsx}').scanSync(GAME)) {
  const text = await Bun.file(`${GAME}/${file}`).text();
  for (const [, list = ''] of text.matchAll(/import \{([^}]*)\} from 'lucide-react'/g))
    for (const one of list.split(',')) {
      const name = one.trim().replace(/ as .*/, '');
      if (name && !name.startsWith('type ')) names.add(name.replace(/Icon$/, ''));
    }
}
const lines: string[] = [];
for (const name of [...names].sort()) {
  const files = [kebab(name), kebab(name).replace(/-(\d)/g, '$1')];
  const folder = `${GAME}/node_modules/lucide-react/dist/esm/icons`;
  const file = files.find((one) => Bun.file(`${folder}/${one}.mjs`).size > 0);
  if (!file) {
    console.log('No icon called', name);
    continue;
  }
  // Some are another name for one
  const other = /from '\.\/(.*)\.mjs'/.exec(await Bun.file(`${folder}/${file}.mjs`).text())?.[1];
  const { __iconData } = await import(`${folder}/${other ?? file}.mjs`);
  const inner = __iconData.node.map(([tag, { key, ...attributes }]: [string, Record<string, string>]) =>
    `<${tag} ${Object.entries(attributes).map(([at, value]) => `${at}='${value}'`).join(' ')}/>`,
  );
  lines.push(`\t&"${kebab(name)}": "${inner.join('')}",`);
}
// Discord's, from the button for signing in
const discord = /<path d='([^']+)'/.exec(await Bun.file(`${GAME}/src/ui/account.tsx`).text())?.[1];
lines.push(`\t&"discord": "<path fill='white' stroke='none' d='${discord}'/>",`);
const logos = await Promise.all(['logo', 'logo-dark', 'paw', 'paw-dark', 'paw-lit', 'paw-lit-dark'].map(async (name) => {
  const svg = (await Bun.file(`${GAME}/public/${name}.svg`).text()).replaceAll('"', "'").replace(/\s*\n\s*/g, ' ').trim();
  return `\t&"${name}": "${svg}",`;
}));
await Bun.write(`${import.meta.dir}/../../made/ui/icons.gd`, `class_name Icons
# Made by tools/bakery/icons.ts. Icons from lucide.dev (ISC License), without what's around every one of them.

const ALL: Dictionary[StringName, String] = {
${lines.join('\n')}
}

const LOGOS: Dictionary[StringName, String] = {
${logos.join('\n')}
}
`);
console.log(lines.length, 'icons');
