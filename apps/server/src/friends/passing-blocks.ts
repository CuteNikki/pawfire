import type { Look } from '@campfire/shared';

/** What tells players apart when they have no account. Only ever kept in memory, never in the database. */
export interface Traces {
  /** Their id at the camp. */
  player: string;
  /** Null for guests. */
  account: string | null;
  /** The id that their browser made up for itself. */
  browser: string | null;
  /** Where they connect from. */
  address: string | null;
}

/** Someone who is blocked for a while, by what they can be told by. */
interface PassingBlock extends Traces {
  id: string;
  name: string;
  look: Look;
  /** The browsers of others who may play from the same address, such as those they live with. */
  others: Set<string>;
  until: number;
}

/** How long it lasts, in ms. Someone else may have the address after that. */
const LASTS = 24 * 60 * 60_000;
/** How often they are looked through for those that are over, in ms. */
const SWEEP = 60_000;
/** How many someone can have. */
const MOST = 100;

function isSame(block: PassingBlock, { player, account, browser, address }: Traces) {
  if (player === block.player || (browser !== null && browser === block.browser)) return true;
  // Those with an account are who they are, wherever they play
  if (account !== null || address === null || address !== block.address) return false;
  return browser === null || !block.others.has(browser);
}

/** All that someone can be told by. Where they are only counts for guests, see `isSame`. */
const tracesOf = ({ player, account, browser, address }: Traces) => [
  `player ${player}`,
  ...(browser === null ? [] : [`browser ${browser}`]),
  ...(account !== null || address === null ? [] : [`address ${address}`]),
];

/**
 * Whom players have blocked for now: guests, who have nothing else to block, and those with a blocked account,
 * who could come back as a guest.
 */
export class PassingBlocks {
  /** By the account of whoever blocks them, or by the ban that keeps them from playing. */
  private blocks = new Map<string, PassingBlock[]>();
  /** Who has a block with that in it, for nobody to have to look through all of them. It's gone together with the block. */
  private blockers = new Map<string, Set<string>>();

  constructor(private now: () => number) {
    setInterval(() => this.sweep(), SWEEP).unref();
  }

  /** Addresses are gone after a day, also if nobody asks for them. */
  sweep() {
    for (const account of this.blocks.keys()) this.of(account);
  }

  private of(account: string) {
    const all = this.blocks.get(account) ?? [];
    const left = all.filter(({ until }) => until > this.now());
    if (left.length < all.length) this.keep(account, left);
    return left;
  }

  /** From now on, someone has these and no others. */
  private keep(account: string, blocks: PassingBlock[]) {
    // Those with an account may come back as a guest, so where they are counts as well
    const allTraces = (some: PassingBlock[] = []) => some.flatMap((block) => tracesOf({ ...block, account: null }));
    for (const trace of allTraces(this.blocks.get(account))) {
      const those = this.blockers.get(trace);
      those?.delete(account);
      if (!those?.size) this.blockers.delete(trace);
    }
    for (const trace of allTraces(blocks))
      this.blockers.set(trace, (this.blockers.get(trace) ?? new Set()).add(account));
    if (blocks.length) this.blocks.set(account, blocks);
    else this.blocks.delete(account);
  }

  /** Who keeps someone away, by their accounts or bans. */
  blockersOf(who: Traces) {
    const maybe = new Set(tracesOf(who).flatMap((trace) => [...(this.blockers.get(trace) ?? [])]));
    return [...maybe].filter((account) => this.has(account, who));
  }

  /** `here` is everyone who plays right now. */
  add(account: string, who: Traces & { name: string; look: Look }, here: Iterable<Traces>) {
    const { player, browser, address, name, look } = who;
    const blocks = this.of(account);
    const others = new Set<string>();
    for (const block of blocks) if (block.address === address) for (const other of block.others) others.add(other);
    if (browser !== null) others.delete(browser);
    for (const one of here)
      if (one.address === address && one.browser !== null && one.browser !== browser) others.add(one.browser);
    const block = {
      id: crypto.randomUUID(),
      player,
      account: who.account,
      browser,
      address,
      name,
      look,
      others,
      until: this.now() + LASTS,
    };
    // Whoever keeps trying is still only one
    const rest = blocks.filter(
      (one) => one.account !== who.account || one.browser !== browser || one.address !== address,
    );
    this.keep(account, [...rest, block].slice(-MOST));
  }

  /** What keeps someone away, if anything does. */
  find(account: string, who: Traces) {
    return who.account === account ? undefined : this.of(account).find((block) => isSame(block, who));
  }

  has(account: string, who: Traces) {
    return this.find(account, who) !== undefined;
  }

  /** The guests among them. */
  guestsOf(account: string) {
    return this.of(account).filter((block) => block.account === null);
  }

  /** Whether there was one with that id. */
  remove(account: string, id: string) {
    const blocks = this.of(account);
    const removed = blocks.find((block) => block.id === id);
    if (!removed) return false;
    const left = blocks.filter((block) => block !== removed);
    // Someone else at the same address may still be blocked
    if (removed.browser !== null) for (const block of left) block.others.add(removed.browser);
    this.keep(account, left);
    return true;
  }

  /** Forgets all of them. */
  clear(account: string) {
    this.keep(account, []);
  }

  /** Forgets how to tell someone whose account isn't blocked anymore. */
  forgive(account: string, other: string) {
    this.keep(
      account,
      this.of(account).filter((block) => block.account !== other),
    );
  }
}
