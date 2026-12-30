import { readdir } from 'node:fs/promises';
import { join } from 'node:path';

/** Compressed copies that lie next to the files, the smallest first. */
const COPIES = [
  { ending: '.br', encoding: 'br' },
  { ending: '.gz', encoding: 'gzip' },
] as const;

/**
 * How long a download waits for someone who takes nothing of it, in seconds, such as a phone in the background or with a bad connection.
 * Bun only waits 10, and then all of it starts over. Everything else keeps that, so that no connections stay open for nothing.
 */
const WAITS = 120;
/** After how long someone counts as still downloading, in ms. Bun forgets it when it's told before the answer has begun. */
const TAKES_LONG = 1000;

const HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'strict-origin-when-cross-origin',
  'Content-Security-Policy': "frame-ancestors 'none'",
};

/** Hands out the built game, for those who'd rather not have another server for that. */
export async function openFiles(folder: string) {
  // Only what's there when it starts, so nobody gets to anything else
  const names = (await readdir(folder, { recursive: true, withFileTypes: true }))
    .filter((entry) => entry.isFile())
    .map((entry) => join(entry.parentPath, entry.name).slice(join(folder, '/').length))
    .filter((name) => !name.startsWith('.'));
  const all = new Set(names);

  return (request: Request, server: Pick<Bun.Server<unknown>, 'timeout'>) => {
    if (request.method !== 'GET' && request.method !== 'HEAD') return null;
    const name = new URL(request.url).pathname.slice(1) || 'index.html';
    if (!all.has(name)) return null;
    // Does nothing once they have all of it
    setTimeout(() => server.timeout(request, WAITS), TAKES_LONG);
    const file = Bun.file(join(folder, name));
    const headers = new Headers({
      ...HEADERS,
      'Content-Type': file.type,
      // The names of those change whenever they do. Browsers that open their last tabs again show what they kept without asking,
      // even with "no-cache", which would be an old game.
      'Cache-Control': name.startsWith('assets/') ? 'public, max-age=31536000, immutable' : 'no-store',
      Vary: 'Accept-Encoding',
    });
    const accepted = request.headers.get('Accept-Encoding') ?? '';
    const copy = COPIES.find(({ ending, encoding }) => accepted.includes(encoding) && all.has(name + ending));
    if (!copy) return new Response(file, { headers });
    headers.set('Content-Encoding', copy.encoding);
    return new Response(Bun.file(join(folder, name + copy.ending)), { headers });
  };
}
