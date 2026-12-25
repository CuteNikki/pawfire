import type { BunRequest } from 'bun';

import { answer, parseJson } from '../http';
import type { Visitors } from './routes';

/** The most a request can be, in bytes, and how often someone can ask, invite or block others in a minute. */
const LARGEST = 1024;
const MOST_ASKED = 20;
/** Ids that aren't any would be an error in the database. */
const ID = /^[\da-f]{8}(?:-[\da-f]{4}){3}-[\da-f]{12}$/i;

export const isId = (value: unknown): value is string => typeof value === 'string' && ID.test(value);

/** Only for those who are signed in. */
export const signedIn =
  ({ accountOf }: Visitors, handle: (account: string, request: BunRequest) => Response | Promise<Response>) =>
  async (request: BunRequest) => {
    const account = await accountOf(request);
    return account ? handle(account, request) : answer({ error: 'signed out' }, 401);
  };

/** What was sent along, with nothing in it if that wasn't an object. */
export async function readBody(request: Request) {
  const text = await request.text();
  const body = text.length <= LARGEST ? parseJson(text) : null;
  return (typeof body === 'object' && body !== null ? body : {}) as Record<string, unknown>;
}

/** Whether an account asks something of others more often than anyone would. */
export function countAsking() {
  const asked = new Map<string, number>();
  setInterval(() => asked.clear(), 60_000).unref();
  return (account: string) => {
    const count = (asked.get(account) ?? 0) + 1;
    asked.set(account, count);
    return count > MOST_ASKED;
  };
}
