// Puts compressed copies next to the built files of the game, which its server hands out to browsers that can read
// them: bun scripts/compress.ts apps/game/dist
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { extname, join } from 'node:path';
import { brotliCompressSync, constants, gzipSync } from 'node:zlib';

/** Pictures and sounds are compressed already. */
const TEXT = new Set(['.html', '.js', '.css', '.svg', '.json']);
/** Smaller ones fit into one packet anyway, in bytes. */
const LEAST = 1400;

const [folder] = process.argv.slice(2);
if (!folder) throw new Error('Which folder?');
for (const entry of readdirSync(folder, { recursive: true, withFileTypes: true })) {
  if (!entry.isFile() || !TEXT.has(extname(entry.name))) continue;
  const path = join(entry.parentPath, entry.name);
  const content = readFileSync(path);
  if (content.length < LEAST) continue;
  writeFileSync(
    `${path}.br`,
    brotliCompressSync(content, { params: { [constants.BROTLI_PARAM_SIZE_HINT]: content.length } }),
  );
  writeFileSync(`${path}.gz`, gzipSync(content, { level: 9 }));
}
