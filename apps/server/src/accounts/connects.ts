import type { DiscordUser } from './discord';

/** How long someone can take at Discord, in ms. */
const LASTS = 600_000;

const newWord = () => Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');
const hash = (word: string) => new Bun.CryptoHasher('sha256').update(word).digest('hex');

interface Connect {
  account: string;
  /** Where the program listens on its own computer. */
  port: number;
  until: number;
  /** Who has come back from Discord, and what the program has to bring for that, as a hash. */
  found: { user: DiscordUser; grant: string } | null;
}

/**
 * Players who are signed in to the program and connect their Discord to that account. Someone could send others the link to that, to get
 * their Discord connected to an account that isn't theirs. So whoever comes back from Discord is only connected once the program has heard
 * of it from the browser on the same computer, as for signing in: see `SignIns.handOver`. All of it is only in memory.
 */
export class Connects {
  /** By what's in their links. */
  private all = new Map<string, Connect>();

  constructor(private now: () => number = () => performance.now()) {}

  /** What goes into the link. An earlier one of the same account is over. */
  start(account: string, port: number) {
    for (const [link, one] of this.all) if (one.account === account || one.until <= this.now()) this.all.delete(link);
    const link = newWord();
    this.all.set(link, { account, port, until: this.now() + LASTS, found: null });
    return link;
  }

  isWaiting(link: string) {
    const one = this.all.get(link);
    return one !== undefined && one.until > this.now();
  }

  /** Someone came back from Discord. Says what their browser brings to which port, or null if nobody waits anymore. */
  handOver(link: string, user: DiscordUser) {
    const one = this.all.get(link);
    if (!one || one.until <= this.now()) return null;
    const grant = newWord();
    one.found = { user, grant: hash(grant) };
    return { port: one.port, grant };
  }

  /** The program of that account brings what its browser has got, once. Null if it isn't that. */
  take(account: string, grant: string) {
    for (const [link, one] of this.all) {
      if (one.account !== account || one.until <= this.now() || one.found?.grant !== hash(grant)) continue;
      this.all.delete(link);
      return one.found.user;
    }
    return null;
  }
}
