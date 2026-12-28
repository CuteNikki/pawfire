// bun tools/publish.ts build/web: gets an exported game ready for its server. All but the page itself goes to assets/, named after what's
// in it, for browsers to keep it until it changes: Godot's own names stay the same, so everything would come again with every visit.
// Next to each is a copy that's compressed as much as possible, as tools/serve.ts and Pawfire's server hand out.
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
/** A compressed copy has to be this much smaller, or it isn't worth unpacking. */
const WORTH = 0.97;

export function publish(folder: string) {
  const used = new Set<string>();
  const hashOf = (...names: string[]) => {
    const hasher = new Bun.CryptoHasher('sha256');
    for (const name of names) hasher.update(readFileSync(join(folder, name)));
    return hasher.digest('hex').slice(0, 10);
  };
  const move = (name: string, to: string) => {
    mkdirSync(dirname(join(folder, to)), { recursive: true });
    renameSync(join(folder, name), join(folder, to));
    for (const one of [to, ...compress(join(folder, to)).map((ending) => to + ending)]) used.add(one);
    return to;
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
  const files = Object.fromEntries(NAMED.filter((name) => existsSync(join(folder, name))).map((name) => [name, moveNamed(name)]));
  const shaders = moveNamed(SHADERS);

  const page = join(folder, 'index.html');
  const replaced = readFileSync(page, 'utf8')
    .replace(/GODOT_CONFIG = (\{.*\});/, (_, config) => `GODOT_CONFIG = ${JSON.stringify({ ...JSON.parse(config), executable: path, mainPack: pack, fileSizes: sizes })};`)
    .replace(`<script src="${ENGINE}.js">`, `<script src="${path}.js">`)
    // Both begin at once, and the page's own script only asks for them later
    .replace(
      `<script src="${SHADERS}" async></script>`,
      `<script>window.pawfireFiles = ${JSON.stringify(files)};</script>
    <link rel="preload" href="${wasm}" as="fetch" type="application/wasm" crossorigin />
    <link rel="preload" href="${pack}" as="fetch" crossorigin />
    <script src="${shaders}" async></script>`,
    );
  for (const part of [pack, `${path}.js`, shaders, 'pawfireFiles = ']) if (!replaced.includes(part)) throw new Error(`The page doesn't have ${part}`);
  writeFileSync(page, replaced);
  compress(page);
  for (const entry of readdirSync(join(folder, ASSETS), { recursive: true, withFileTypes: true })) {
    const file = join(entry.parentPath, entry.name);
    if (entry.isFile() && !used.has(file.slice(join(folder, '/').length))) rmSync(file);
  }
  return [...used];
}

/** Puts compressed copies next to a file, and says which. Those with the same content have the same name, so they're only made once. */
function compress(path: string) {
  const copies = [
    ['.br', (content: Buffer) => brotliCompressSync(content, { params: { [constants.BROTLI_PARAM_SIZE_HINT]: content.length, [constants.BROTLI_PARAM_LGWIN]: constants.BROTLI_MAX_WINDOW_BITS } })],
    ['.gz', (content: Buffer) => gzipSync(content, { level: 9 })],
  ] as const;
  const content = readFileSync(path);
  return copies
    .filter(([ending, pack]) => {
      const isNamed = path.includes(`/${ASSETS}/`);
      if (isNamed && existsSync(path + ending)) return true;
      const packed = pack(content);
      if (packed.length > content.length * WORTH) return false;
      writeFileSync(path + ending, packed);
      return true;
    })
    .map(([ending]) => ending);
}

const [folder] = process.argv.slice(2);
if (import.meta.main) {
  if (!folder) throw new Error('Which folder?');
  const mega = (path: string) => (Bun.file(join(folder, path)).size / 1e6).toFixed(2);
  const all = publish(folder);
  for (const one of all.filter((name) => !/\.(br|gz)$/.test(name) && Number(mega(name)) >= 0.05))
    console.log(`${one}: ${mega(one)} MB${all.includes(`${one}.br`) ? `, ${mega(`${one}.br`)} on its way` : ''}`);
}
