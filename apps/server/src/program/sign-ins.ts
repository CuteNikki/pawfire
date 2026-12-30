/** What the game can run on outside of a browser, in the words of the page that asks about it. Anything else is no name at all:
 * whoever starts it could make one up that sounds like something else. */
export const DEVICES = {
  windows: 'a Windows computer',
  linux: 'a Linux computer',
  mac: 'a Mac',
  other: 'another device',
} as const;
export type Device = keyof typeof DEVICES;

/** How long someone can take to sign in, in seconds. */
export const LASTS = 600;
/** Letters that nobody mixes up and that make no words. */
const LETTERS = 'BCDFGHJKLMNPQRSTVWXZ';
const HALF = 4;
/** How many can wait at once, for everyone, and for those in one home, who could be many in a school. */
const MOST = 5000;
const MOST_AT_HOME = 20;
/** How often those that are over are looked for, in ms. */
const SWEEP = 60_000;

const hash = (secret: string) => new Bun.CryptoHasher('sha256').update(secret).digest('hex');
const HASH = /^[\da-f]{64}$/;

/** A program that waits for its player to sign in with a browser. */
export interface SignIn {
  /** What the player compares, and types in when the browser is on another device. It's of no use for getting in. */
  code: string;
  device: Device;
  /** Where the program is, if that can be told. */
  address: string | null;
  until: number;
  /** The account it gets into, once someone has said yes. */
  account: string | null;
  /** Where the program listens on its own computer, for a browser there to hand it what lets it in. */
  port: number | null;
  /** What a browser was given for that, as a hash, and the account it's for. */
  handed: { hash: string; account: string } | null;
}

/** Programs only get ports that nobody has reserved. */
export const isPort = (port: unknown): port is number =>
  typeof port === 'number' && Number.isInteger(port) && port >= 1024 && port <= 65_535;
const newGrant = () => Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');

function newCode() {
  let letters = '';
  // Bytes from here on would make the first letters more likely
  const fair = 256 - (256 % LETTERS.length);
  while (letters.length < HALF * 2)
    for (const byte of crypto.getRandomValues(new Uint8Array(HALF * 2)))
      if (byte < fair && letters.length < HALF * 2) letters += LETTERS[byte % LETTERS.length];
  return `${letters.slice(0, HALF)}-${letters.slice(HALF)}`;
}

/** As someone may type it: in small letters, or without the line. Null if it can't be one. */
export function readCode(text: unknown) {
  if (typeof text !== 'string') return null;
  const letters = text.toUpperCase().replace(/[\s-]/g, '');
  if (letters.length !== HALF * 2 || [...letters].some((letter) => !LETTERS.includes(letter))) return null;
  return `${letters.slice(0, HALF)}-${letters.slice(HALF)}`;
}

/**
 * Programs that want to be signed in. Each has made up a secret and only told its hash, so that nobody else can fetch what
 * the player says yes to, whatever they have seen. All of it is only in memory: after a restart, players start over.
 */
export class SignIns {
  /** By the hashes of their secrets, until the program knows how it went. */
  private all = new Map<string, SignIn>();
  /** By their codes. They stay for as long as they would have lasted, for those who press twice. */
  private codes = new Map<string, SignIn>();

  constructor(private now: () => number = () => performance.now()) {
    setInterval(() => this.sweep(), SWEEP).unref();
  }

  sweep() {
    for (const some of [this.all, this.codes])
      for (const [name, { until }] of some) if (until <= this.now()) some.delete(name);
  }

  /** Null when it can't be one, or when there are too many already. */
  start(secretHash: unknown, device: Device, address: string | null, port?: unknown) {
    if (typeof secretHash !== 'string' || !HASH.test(secretHash) || this.all.has(secretHash)) return null;
    this.sweep();
    if (this.all.size >= MOST) return null;
    if (address !== null) {
      const atHome = [...this.all.values()].filter((other) => other.address === address);
      if (atHome.length >= MOST_AT_HOME) return null;
    }
    let code = newCode();
    while (this.codes.has(code)) code = newCode();
    const signIn: SignIn = {
      code,
      device,
      address,
      until: this.now() + LASTS * 1000,
      account: null,
      port: isPort(port) ? port : null,
      handed: null,
    };
    this.all.set(secretHash, signIn);
    this.codes.set(code, signIn);
    return signIn;
  }

  /** Whoever still waits with this code. */
  find(code: string) {
    const signIn = this.codes.get(code);
    return signIn && signIn.account === null && signIn.until > this.now() ? signIn : null;
  }

  /** Someone who has compared the code lets the program into their account, and nobody else can after that. */
  accept(code: string, account: string) {
    const signIn = this.codes.get(code);
    if (!signIn || signIn.until <= this.now()) return false;
    signIn.account ??= account;
    return signIn.account === account;
  }

  /**
   * Someone lets the program on their own computer into their account. That only works with what this returns, which their
   * browser brings to the program there. So it's no use for a program on another computer, and nobody has to compare codes.
   */
  handOver(code: string, account: string) {
    const signIn = this.find(code);
    if (!signIn?.port) return null;
    const grant = newGrant();
    signIn.handed = { hash: hash(grant), account };
    return { grant, port: signIn.port };
  }

  /** Whether it was already handed to the program on this account's computer, or has let it in. For those who press twice. */
  stateFor(code: string, account: string) {
    const signIn = this.codes.get(code);
    if (signIn?.account === account) return 'in';
    return this.find(code)?.handed?.account === account ? 'handed' : null;
  }

  /** It isn't theirs, so nobody can say yes to it anymore. */
  decline(code: string) {
    const signIn = this.find(code);
    if (signIn) this.forget(signIn);
  }

  /** Nobody gets into this account with what was allowed until now. */
  forgetAccount(account: string) {
    for (const signIn of [...this.all.values()])
      if (signIn.account === account || signIn.handed?.account === account) this.forget(signIn);
  }

  private forget(signIn: SignIn) {
    this.codes.delete(signIn.code);
    for (const [secretHash, other] of this.all) if (other === signIn) this.all.delete(secretHash);
  }

  /** What the program gets with its secret: an account, but only once. `grant` is what a browser has brought to it. */
  take(secret: string, grant?: string): { status: 'waiting' | 'over' } | { status: 'accepted'; account: string } {
    const secretHash = hash(secret);
    const signIn = this.all.get(secretHash);
    if (!signIn || signIn.until <= this.now()) return { status: 'over' };
    const isHanded = signIn.handed !== null && grant !== undefined && hash(grant) === signIn.handed.hash;
    const account = signIn.account ?? (isHanded ? signIn.handed!.account : null);
    if (account === null) return { status: 'waiting' };
    // Nobody can say yes to it for another account anymore
    signIn.account = account;
    this.all.delete(secretHash);
    return { status: 'accepted', account };
  }

  /** The player doesn't want to anymore, so a page that's still open must not work either. */
  cancel(secret: string) {
    const signIn = this.all.get(hash(secret));
    if (signIn) this.forget(signIn);
  }
}
