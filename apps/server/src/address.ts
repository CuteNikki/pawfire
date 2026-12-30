/**
 * Everyone in a home shares the first 56 bits of an IPv6 address, and can use any of the rest. That's three of its eight parts, and half
 * of the fourth one.
 */
const HOME_PARTS = 3;
const HOME_HALF = 0xff00;

/** The part of an IPv6 address that everyone in a home shares. An IPv4 one is shared as it is. */
function homeOf(address: string) {
  const v4 = /^(?:::ffff:)?(\d+(?:\.\d+){3})$/i.exec(address)?.[1];
  if (v4) return v4;
  if (!address.includes(':')) return null;
  const [start = '', end] = address.toLowerCase().split('::');
  const parts = start ? start.split(':') : [];
  const last = end ? end.split(':') : [];
  if (end !== undefined) parts.push(...Array<string>(Math.max(0, 8 - parts.length - last.length)).fill('0'), ...last);
  const half = (parseInt(parts[HOME_PARTS] ?? '', 16) & HOME_HALF).toString(16);
  return [...parts.slice(0, HOME_PARTS).map((part) => part.replace(/^0+(?=.)/, '')), half].join(':');
}

/**
 * Where a request comes from, or null if that can't be told. `proxies` is how many reverse proxies it went through:
 * each adds who it heard from at the end, and anything before that may be made up.
 */
export function addressOf(request: Request, direct: string | undefined, proxies: number) {
  const forwarded = request.headers.get('X-Forwarded-For');
  // Without knowing the proxies, everyone would seem to be at the same place
  if (proxies === 0) return forwarded === null && direct ? homeOf(direct) : null;
  const from = forwarded?.split(',').at(-proxies)?.trim();
  return from ? homeOf(from) : null;
}

/** Whether two addresses are of different homes. An old kind of address and a new one can be of the same. */
export const areApart = (one: string | null, other: string | null) =>
  one !== null && other !== null && one.includes(':') === other.includes(':') && one !== other;
