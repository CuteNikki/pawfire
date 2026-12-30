// bun tools/publish.ts build/next build/web: puts an exported game where its server hands it out, while others play it from there.
// All but the page itself goes to assets/, named after what's in it, for browsers to keep it until it changes: Godot's own names stay
// the same, so everything would come again with every visit. Next to each is a copy that's compressed as much as possible, as
// tools/serve.ts and Pawfire's server hand out. With only one folder, the game stays in that one.
// Nobody finds anything missing meanwhile: everything is made in the first folder, then what's new goes to the second one, then the page
// is another one, and only then what's old goes. Tabs that are open load some files later, so those of the builds before stay a while.
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, extname, join } from 'node:path';
import { brotliCompressSync, constants, gzipSync } from 'node:zlib';

const ASSETS = 'assets';
/** What begins with this is the engine, which looks for its other parts by the same name. */
const ENGINE = 'index';
const PACK = `${ENGINE}.pck`;
/** What the page and the game look for with `window.pawfireFiles`: see BrowserPage.address_of. */
const NAMED = ['things.pck', 'sounds.pck', 'shaders.bin', 'voices.js'];
const SHADERS = 'shaders.js';
const PAGE = 'index.html';
/** Which build it is, as in the game itself: see export.sh. */
const NUMBER = process.env.PAWFIRE_BUILD?.split(' ')[0] ?? '?';
/**
 * What only a server that everyone knows has: the picture in link previews, which needs a whole address, PUBLIC_URL=https://..., and where
 * the terms and the privacy policy are, on its website, SITE_URL=https://...
 */
function linksOf({ PUBLIC_URL, SITE_URL } = process.env) {
  const property = (name: string, content: string) => `<meta property="${name}" content="${content}" />`;
  const [title, words] = ['Pawfire', 'A cozy little island for you and your friends, right in your browser.'];
  return [
    ...(PUBLIC_URL
      ? [
          property('og:title', title),
          property('og:description', words),
          property('og:type', 'website'),
          property('og:url', new URL('/', PUBLIC_URL).href),
          property('og:image', new URL('/share.jpg', PUBLIC_URL).href),
          property('og:image:width', '1200'),
          property('og:image:height', '630'),
          property('og:image:alt', 'The Pawfire logo under northern lights'),
          '<meta name="twitter:card" content="summary_large_image" />',
        ]
      : []),
    ...(SITE_URL
      ? [
          `<link rel="terms-of-service" href="${new URL('/terms', SITE_URL).href}" />`,
          `<link rel="privacy-policy" href="${new URL('/privacy', SITE_URL).href}" />`,
        ]
      : []),
  ];
}
/** A compressed copy has to be this much smaller, or it isn't worth unpacking. */
const WORTH = 0.97;
const COPIES = [
  [
    '.br',
    (content: Buffer) =>
      brotliCompressSync(content, {
        params: {
          [constants.BROTLI_PARAM_SIZE_HINT]: content.length,
          [constants.BROTLI_PARAM_LGWIN]: constants.BROTLI_MAX_WINDOW_BITS,
        },
      }),
  ],
  ['.gz', (content: Buffer) => gzipSync(content, { level: 9 })],
] as const;
const PAGES = [PAGE, ...COPIES.map(([ending]) => PAGE + ending)];
/** Which files each build has, the newest first. */
const BUILDS = '.builds.json';
/** The files of so many builds before the newest one stay. */
const KEEPS = 2;

const filesIn = (folder: string) =>
  readdirSync(folder, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => join(entry.parentPath, entry.name).slice(join(folder, '/').length));

/** Returns what the page needs, without the page. */
export function publish(from: string, to = from) {
  const missing = [PAGE, `${ENGINE}.js`, `${ENGINE}.wasm`, PACK, SHADERS, ...NAMED].filter(
    (name) => !Bun.file(join(from, name)).size,
  );
  if (missing.length) throw new Error(`Nothing is published, as ${from} doesn't have ${missing.join(', ')}`);
  mkdirSync(to, { recursive: true });
  const before = filesIn(to).filter((name) => name !== BUILDS && !PAGES.includes(name));
  const files = prepare(from, to);

  // Those from before there was a list count as one build
  const list = join(to, BUILDS);
  const builds: string[][] = existsSync(list) ? JSON.parse(readFileSync(list, 'utf8')) : [before];
  const isSame = (build: string[]) => build.length === files.length && build.every((name) => files.includes(name));
  const all = [files, ...builds.filter((build) => !isSame(build))];
  const kept = all.slice(0, KEEPS + 1);

  if (from !== to)
    for (const name of files) {
      // What's named after its content is there already if anything with that name is
      if (name.startsWith(`${ASSETS}/`) && existsSync(join(to, name))) continue;
      mkdirSync(dirname(join(to, name)), { recursive: true });
      renameSync(join(from, name), join(to, name));
    }
  // Before the page, for nothing to be forgotten if this ends in between
  writeFileSync(join(from, BUILDS), JSON.stringify(kept));
  if (from !== to) for (const name of [BUILDS, ...PAGES]) renameSync(join(from, name), join(to, name));

  const stays = new Set(kept.flat());
  const goes = new Set(all.slice(KEEPS + 1).flat());
  for (const name of goes) if (!stays.has(name)) rmSync(join(to, name), { force: true });
  return files;
}

/** Names and compresses everything where it is, and has the page look for it there. Copies that are in `to` already aren't made again. */
function prepare(folder: string, to: string) {
  const files = new Set<string>();
  const hashOf = (...names: string[]) => {
    const hasher = new Bun.CryptoHasher('sha256');
    for (const name of names) hasher.update(readFileSync(join(folder, name)));
    return hasher.digest('hex').slice(0, 10);
  };
  const move = (name: string, path: string) => {
    mkdirSync(dirname(join(folder, path)), { recursive: true });
    renameSync(join(folder, name), join(folder, path));
    for (const one of [path, ...compress(folder, path, to)]) files.add(one);
    return path;
  };
  const moveNamed = (name: string) => {
    const ending = extname(name);
    return move(name, `${ASSETS}/${name.slice(0, -ending.length)}-${hashOf(name)}${ending}`);
  };

  const engine = readdirSync(folder).filter((name) => name.startsWith(`${ENGINE}.`) && /\.(js|wasm)$/.test(name));
  const path = `${ASSETS}/engine-${hashOf(...engine.sort())}/${ENGINE}`;
  const sizes: Record<string, number> = {};
  const wasm = `${path}.wasm`;
  sizes[wasm] = Bun.file(join(folder, `${ENGINE}.wasm`)).size;
  for (const name of engine) move(name, path + name.slice(ENGINE.length));
  const packSize = Bun.file(join(folder, PACK)).size;
  const pack = moveNamed(PACK);
  sizes[pack] = packSize;
  const named = Object.fromEntries(NAMED.map((name) => [name, moveNamed(name)]));
  const shaders = moveNamed(SHADERS);
  // Pictures of the page, which keep their names
  for (const entry of readdirSync(folder, { withFileTypes: true }))
    if (entry.isFile() && entry.name !== BUILDS && !PAGES.includes(entry.name)) files.add(entry.name);

  const page = join(folder, PAGE);
  const replaced = readFileSync(page, 'utf8')
    .replace(
      /GODOT_CONFIG = (\{.*\});/,
      (_, config) =>
        `GODOT_CONFIG = ${JSON.stringify({ ...JSON.parse(config), executable: path, mainPack: pack, fileSizes: sizes })};`,
    )
    .replace('<p id="build" aria-hidden="true"></p>', `<p id="build" aria-hidden="true">Build ${NUMBER}</p>`)
    .replace(`<script src="${ENGINE}.js">`, `<script src="${path}.js">`)
    .replace('</head>', () => [...linksOf().map((one) => `  ${one}\n  `), '</head>'].join(''))
    // Both begin at once, and the page's own script only asks for them later
    .replace(
      `<script src="${SHADERS}" async></script>`,
      `<script>window.pawfireFiles = ${JSON.stringify(named)};</script>
    <link rel="preload" href="${wasm}" as="fetch" type="application/wasm" crossorigin />
    <link rel="preload" href="${pack}" as="fetch" crossorigin />
    <script src="${shaders}" async></script>`,
    );
  for (const part of [pack, `${path}.js`, shaders, 'pawfireFiles = ', `Build ${NUMBER}`])
    if (!replaced.includes(part)) throw new Error(`The page doesn't have ${part}`);
  writeFileSync(page, replaced);
  compress(folder, PAGE);
  return [...files];
}

/** Puts compressed copies next to a file, and says which. With `to`, those that are there have the same content and stay. */
function compress(folder: string, name: string, to?: string) {
  const content = readFileSync(join(folder, name));
  return COPIES.filter(([ending, pack]) => {
    if (to && existsSync(join(to, name + ending))) return true;
    const packed = pack(content);
    if (to && packed.length > content.length * WORTH) return false;
    writeFileSync(join(folder, name + ending), packed);
    return true;
  }).map(([ending]) => name + ending);
}

const [from, to = from] = process.argv.slice(2);
if (import.meta.main) {
  if (!from) throw new Error('Which folder?');
  const mega = (path: string) => (Bun.file(join(to!, path)).size / 1e6).toFixed(2);
  const all = publish(from, to);
  for (const one of all.filter((name) => !/\.(br|gz)$/.test(name) && Number(mega(name)) >= 0.05))
    console.log(`${one}: ${mega(one)} MB${all.includes(`${one}.br`) ? `, ${mega(`${one}.br`)} on its way` : ''}`);
}
