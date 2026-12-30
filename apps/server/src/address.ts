/** An IPv6 address has eight parts of 16 bits. The first three and some bits of the next one say where it is. */
const PARTS = 3;
/** Everyone in a home shares the first 56 bits, and can use any of the rest. */
const HOME = 0xff00;
/** Those in one network share the first 64. A home can have many, but with some providers the one next to it is someone else's. */
const NETWORK = 0xffff;

/** The part of an IPv6 address that everyone in a home or a network shares. An IPv4 one is shared as it is. */
function sharedPartOf(address: string, bits: number) {
  const v4 = /^(?:::ffff:)?(\d+(?:\.\d+){3})$/i.exec(address)?.[1];
  if (v4) return v4;
  if (!address.includes(':')) return null;
  const [start = '', end] = address.toLowerCase().split('::');
  const parts = start ? start.split(':') : [];
  const last = end ? end.split(':') : [];
  if (end !== undefined) parts.push(...Array<string>(Math.max(0, 8 - parts.length - last.length)).fill('0'), ...last);
  const next = (parseInt(parts[PARTS] ?? '', 16) & bits).toString(16);
  return [...parts.slice(0, PARTS).map((part) => part.replace(/^0+(?=.)/, '')), next].join(':');
}

/**
 * From which home a request comes, or null if that can't be told. `proxies` is how many reverse proxies it went through:
 * each adds who it heard from at the end, and anything before that may be made up.
 */
export function addressOf(request: Request, direct: string | undefined, proxies: number, bits = HOME) {
  const forwarded = request.headers.get('X-Forwarded-For');
  // Without knowing the proxies, everyone would seem to be at the same place
  if (proxies === 0) return forwarded === null && direct ? sharedPartOf(direct, bits) : null;
  const from = forwarded?.split(',').at(-proxies)?.trim();
  return from ? sharedPartOf(from, bits) : null;
}

/** The same for the network, for warning someone: rather once too often at home than not at all about a stranger. */
export const networkOf = (request: Request, direct: string | undefined, proxies: number) =>
  addressOf(request, direct, proxies, NETWORK);

/** Addresses of this machine or a network at home, which is all that comes through some proxies. */
const PRIVATE = /^(?:127|10|192\.168|172\.(?:1[6-9]|2\d|3[01])|169\.254)\.|^(?:0:0:0:|f[cd]|fe[89ab])/;

/** The network of whoever plays, or null where everyone may seem to be at the same place. For what can keep others out. */
export function publicNetworkOf(...from: Parameters<typeof networkOf>) {
  const network = networkOf(...from);
  return network === null || PRIVATE.test(network) ? null : network;
}

/** Whether two addresses are of different homes, or different networks. An old kind of address and a new one can be of the same. */
export const areApart = (one: string | null, other: string | null) =>
  one !== null && other !== null && one.includes(':') === other.includes(':') && one !== other;
