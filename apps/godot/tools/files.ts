// Hands out a published game (tools/publish.ts) as Pawfire's server does, but looks at the folder each time, for a new build to be there
// at once
import { join } from 'node:path';

/** Compressed copies that lie next to the files, the smallest first. */
const COPIES = [
  { ending: '.br', encoding: 'br' },
  { ending: '.gz', encoding: 'gzip' },
] as const;
const ASSETS = 'assets/';
/** Nobody gets those, or anything outside of the folder. */
const HIDDEN = /(^|\/)\./;

/** Whether a browser takes that: `gzip, br;q=0` is gzip only. */
export function takes(accepted: string | null, encoding: string) {
  return (accepted ?? '').split(',').some((one) => {
    const [name, ...parameters] = one
      .trim()
      .toLowerCase()
      .split(/\s*;\s*/);
    return name === encoding && !parameters.some((parameter) => /^q=0(\.0*)?$/.test(parameter));
  });
}

// Browsers that open their last tabs again show what they kept without asking, even with "no-cache": an old game, in this case
const KEEPS_NOTHING = 'no-store';

export function openGame(folder: string) {
  const small = new Map<string, Uint8Array<ArrayBuffer>>();
  return async (name: string, request: Request) => {
    const path = name || 'index.html';
    const file = Bun.file(join(folder, path));
    if (HIDDEN.test(path) || !(await file.exists())) return new Response(null, { status: 404 });
    const isNamed = path.startsWith(ASSETS);
    const headers = {
      'Content-Type': file.type,
      'Cache-Control': isNamed ? 'public, max-age=31536000, immutable' : KEEPS_NOTHING,
      Vary: 'Accept-Encoding',
    };
    const accepted = request.headers.get('Accept-Encoding');
    if (isNamed)
      for (const { ending, encoding } of COPIES) {
        const copy = Bun.file(join(folder, path + ending));
        if (takes(accepted, encoding) && (await copy.exists()))
          return new Response(copy, { headers: { ...headers, 'Content-Encoding': encoding } });
      }
    if (isNamed || !takes(accepted, 'gzip')) return new Response(file, { headers });
    const key = path + file.lastModified;
    let bytes = small.get(key);
    if (!bytes) small.set(key, (bytes = Bun.gzipSync(await file.bytes())));
    return new Response(bytes, { headers: { ...headers, 'Content-Encoding': 'gzip' } });
  };
}
