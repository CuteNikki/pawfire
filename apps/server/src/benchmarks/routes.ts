import type { BunRequest } from 'bun';
import { gunzipSync } from 'node:zlib';

import { isId } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import { answer, onlyFrom, parseJson, safely, type Handler, type Routes } from '../http';
import { RateLimit } from '../rate-limit';
import type { BenchmarkStore } from './benchmark-store';

/** How large a report can be as it's sent, in characters, and once it's unpacked, in bytes. */
const LARGEST_SENT = 60_000;
const LARGEST = 300_000;
/** How they all begin. */
const BEGINS = '# Pawfire benchmark';
/** How many everyone together can share, and in how many ms. A run takes minutes, so that's more than there will ever be. */
const SHARED = [30, 10 * 60_000] as const;
const CLEAN = 24 * 60 * 60_000;

/** What's in `{ report }`, which is packed with gzip and written in base64, or null if that isn't a report. */
export function parseBenchmark(sent: string): string | null {
  if (sent.length > LARGEST_SENT) return null;
  const body = parseJson(sent) as { report?: unknown } | null;
  if (typeof body?.report !== 'string') return null;
  try {
    const bytes = gunzipSync(Buffer.from(body.report, 'base64'), { maxOutputLength: LARGEST });
    const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
    // The database can't keep that one
    return text.startsWith(BEGINS) && !text.includes('\0') ? text : null;
  } catch {
    return null;
  }
}

/** For everyone to share what the benchmark found on their device, and for developers to read it. Nobody learns who it was. */
export function benchmarkRoutes(store: BenchmarkStore, { origin, visitorOf }: Visitors): Routes {
  const limit = new RateLimit(...SHARED, Date.now());
  setInterval(() => {
    store.clean().catch((error: unknown) => console.error('Deleting old benchmarks:', error));
  }, CLEAN).unref();
  /** Everyone else doesn't even learn that there is something. */
  const developer =
    (handle: (request: BunRequest) => Response | Promise<Response>): Handler =>
    async (request) =>
      (await visitorOf(request))?.role === 'developer' ? handle(request) : answer({ error: 'no such thing' }, 404);
  const one = (handle: (id: string) => Promise<Response>) =>
    developer((request) => {
      const { id } = (request as BunRequest<'/:id'>).params;
      return isId(id) ? handle(id) : answer({ error: 'no such thing' }, 404);
    });

  return {
    '/api/benchmarks': {
      GET: safely(developer(async () => answer({ benchmarks: await store.list() }))),
      POST: onlyFrom(origin, async (request) => {
        const report = parseBenchmark(await request.text());
        if (report === null) return answer({ error: 'not a benchmark' }, 400);
        if (!limit.take(Date.now())) return answer({ error: 'too often' }, 429);
        await store.add(report);
        return answer({});
      }),
    },
    '/api/benchmarks/:id': {
      GET: safely(
        one(async (id) => {
          const report = await store.read(id);
          return report === null ? answer({ error: 'no such thing' }, 404) : answer({ report });
        }),
      ),
      DELETE: onlyFrom(
        origin,
        one(async (id) => {
          await store.drop(id);
          return answer({});
        }),
      ),
    },
  };
}
