import {
  changeSky,
  isSizeFor,
  openSky,
  type CampDetail,
  type CampDetails,
  type CampEdit,
  type CampListing,
  type ClientEvent,
  type OwnCamp,
  type SkyChange,
} from '@pawfire/shared';

import { KEPT } from '../moderation/kept';
import { Camp, type Editor } from './camp';
import { CampKeeper } from './camp-keeper';
import type { CampStore, StoredCamp } from './camp-store';
import { Islands, type MakeIsland } from './islands';

/** How long a camp stays open after the last one has left, in ms, for someone who only lost their connection. */
const LINGERS = 60_000;

/**
 * How someone's visit ended: the connection just broke, their game closed it, or they were sent out. A game closes it when someone leaves,
 * but also when it has been silent for too long, and then comes back by itself.
 */
export type Ending = 'lost' | 'closed' | 'sent-out';

interface OpenCamp {
  /** In the database. */
  id: string;
  camp: Camp;
  owner: string;
  keeper: CampKeeper;
  /** When someone was last there, or on their way. */
  lastUsed: number;
}

const listingOf = ({ about, shown }: Camp): CampListing => ({ ...about, players: shown });

/** All the camps on this server: everyone's, which is always open, and those that someone owns, while they're used. */
export class Camps {
  readonly everyones: Camp;
  private everyonesKeeper: CampKeeper | null;
  /** By their codes. */
  private open = new Map<string, OpenCamp>();
  private opening = new Map<string, Promise<OpenCamp | null>>();
  /** The codes that camps had before, for as long as someone may come back with one, and what they have by now. */
  private former = new Map<string, { id: string; code: string }>();
  /**
   * Who may be back at which camp in a moment, and since when, by their browsers. `player` is the id they have to say then, or null if they
   * surely lost the connection. No longer than anything else is remembered of whoever left.
   */
  private lost = new Map<string, { id: string; player: string | null; at: number }>();
  private islands: Islands;

  /** Hears when a camp's owner has turned the voice chat there on. */
  onVoice: (camp: Camp) => void = () => {};
  /** Hears what was changed at someone's camp, by its id in the database, or at everyone's without one. */
  onEdit: (id: string | null, by: Editor, edits: CampEdit[]) => void = () => {};

  /** Without accounts nobody can own a camp, and anyone can change the only one there is. */
  constructor(
    private store: CampStore | null,
    private hasAccounts: boolean,
    private now: () => number = () => performance.now(),
    private make: MakeIsland | null = null,
  ) {
    this.islands = new Islands(now, make);
    const camp = new Camp(undefined, undefined, undefined, undefined, hasAccounts ? 'nobody' : 'anyone');
    camp.onEdit = (by, edits) => this.onEdit(null, by, edits);
    camp.onVoice = () => this.onVoice(camp);
    this.everyones = camp;
    this.everyonesKeeper =
      store &&
      new CampKeeper(
        camp,
        () => store.saveEveryones(camp.about, camp.savedSky()),
        () => store.everyones(),
      );
  }

  /** Opens the camp with this code, or everyone's without one. Null if there is none. */
  async find(code: string | null): Promise<Camp | null> {
    if (code === null) return this.everyones;
    let found = this.open.get(code) ?? null;
    if (!found) {
      // Together with whoever else is on their way there
      const opening = this.opening.get(code) ?? this.load(code).finally(() => this.opening.delete(code));
      this.opening.set(code, opening);
      found = await opening;
    }
    if (found) found.lastUsed = this.now();
    return found?.camp ?? null;
  }

  /**
   * The camp that had this code before, for whoever was there until a moment ago: their game may not have heard of the new one. Null for
   * everyone else, as if there had never been such a code. `was` is the id they had there, which only games that come back by themselves say.
   */
  async findAgain(code: string, browser: string | null, was?: string): Promise<Camp | null> {
    const now = this.former.get(code);
    if (!now || browser === null) return null;
    const lost = this.lost.get(browser);
    const mayReturn = lost?.id === now.id && (lost.player === null || lost.player === was);
    return mayReturn || this.open.get(now.code)?.camp.has(browser) ? this.find(now.code) : null;
  }

  /** Someone isn't at a camp anymore, where they were `player`. */
  left({ id }: Camp, browser: string | null, player: string, ending: Ending) {
    if (browser === null) return;
    if (id === null || ending === 'sent-out') this.lost.delete(browser);
    else this.lost.set(browser, { id, player: ending === 'lost' ? null : player, at: this.now() });
  }

  /** Gives a camp another code. Whoever is there stays. Null if it isn't in the database anymore. */
  async recode(camp: Camp) {
    const { id } = camp;
    const before = camp.about.code;
    const code = id === null ? null : ((await this.store?.recode(id)) ?? null);
    if (id === null || before === null || code === null) return null;
    const open = this.open.get(before);
    if (open) {
      this.open.delete(before);
      this.open.set(code, open);
    }
    for (const one of this.former.values()) if (one.id === id) one.code = code;
    this.former.set(before, { id, code });
    camp.recode(code);
    return code;
  }

  /** Makes the island of a camp that has just opened, for whoever is on their way there. */
  async ready(camp: Camp) {
    const { unmade } = camp;
    const land = unmade && this.make && (await this.make(unmade));
    if (land && camp.unmade) camp.prepare(land);
  }

  private async load(code: string) {
    const stored = this.hasAccounts ? await this.store?.byCode(code) : null;
    if (!stored) return null;
    const opened = this.openStored(stored);
    this.open.set(code, opened);
    return opened;
  }

  private openStored({ id, owner, campModerators, about, sky }: StoredCamp): OpenCamp {
    const camp = new Camp(undefined, undefined, undefined, about, { account: owner }, new Set(campModerators));
    camp.id = id;
    camp.restoreSky(sky);
    // Once its owner's account is gone, there is nothing left to write it to
    camp.onEdit = (by, edits) => void (camp.ownedBy !== null && this.onEdit(id, by, edits));
    camp.onVoice = () => this.onVoice(camp);
    const keeper = new CampKeeper(camp, async () => this.store?.save(id, camp.about, camp.savedSky()));
    return { id, camp, owner, keeper, lastUsed: this.now() };
  }

  /** A camp that someone looks after, with its id in the database: their own without a code. Null if they don't. */
  async lookedAfterBy(account: string, code: string | null) {
    const found = code ?? (await this.ownedBy(account))?.code;
    const camp = found ? await this.find(found) : null;
    const rank = camp?.rankOf(account);
    const open = found && this.open.get(found);
    return camp && rank && open ? { id: open.id, camp, rank } : null;
  }

  /** Those that anyone can join: everyone's first, and then where the most are. */
  list(): CampListing[] {
    const others = [...this.open.values()]
      .map(({ camp }) => camp)
      .filter((camp) => camp.about.isPublic && camp.shown > 0);
    return [this.everyones, ...others.toSorted((a, b) => b.shown - a.shown)].map(listingOf);
  }

  /** What there is to know about a camp before joining it. */
  async look(code: string): Promise<CampListing | null> {
    const there = this.open.get(code);
    if (there) return listingOf(there.camp);
    const stored = this.hasAccounts ? await this.store?.byCode(code) : null;
    return stored ? { ...stored.about, players: 0 } : null;
  }

  async ownedBy(account: string): Promise<CampListing | null> {
    const there = this.open.values().find(({ owner }) => owner === account);
    if (there) return listingOf(there.camp);
    const stored = await this.store?.byOwner(account);
    return stored ? { ...stored.about, players: 0 } : null;
  }

  /** Someone's own camp to look at or change, which opens it. Null if they have none. */
  async own(
    account: string,
    details: CampDetails | null = null,
    changes: SkyChange[] = [],
    changed: CampDetail[] | null = null,
  ): Promise<OwnCamp | null> {
    const code = (await this.ownedBy(account))?.code;
    const camp = code ? await this.find(code) : null;
    if (!camp) return null;
    camp.change(null, changes);
    if (details) this.islands.pick(camp, this.wantedFrom(camp, details, changed), (rest) => camp.change(rest, []));
    // Their own menu goes on with what they picked, also if the camp isn't there yet
    const about = { ...listingOf(camp), ...this.islands.wantedAt(camp) };
    return { camp: about, sky: camp.savedSky(), now: Date.now(), hasTeam: true };
  }

  /** Someone at a camp wants it to be different. Only its owner can take it to another island. */
  changeFrom(camp: Camp, player: string, account: string | null, event: Extract<ClientEvent, { type: 'details' }>) {
    const details = this.wantedFrom(camp, event.details, event.changed);
    if (camp.isOwnedBy(account) && isSizeFor(camp.about, details.size))
      this.islands.pick(camp, details, (rest) => camp.handle(player, { ...event, details: rest }));
    else camp.handle(player, { ...event, details });
  }

  /** What a camp should be like: as it is or will soon be, with what someone changed. Games that don't say what that is mean all of it. */
  private wantedFrom(camp: Camp, details: CampDetails, changed: CampDetail[] | null = null): CampDetails {
    if (!changed) return details;
    const wanted = Object.fromEntries(changed.map((detail) => [detail, details[detail]]));
    return { ...camp.about, ...this.islands.wantedAt(camp), ...wanted };
  }

  /** Makes someone's camp, with the sky they want. Null if they have one already. */
  async create(account: string, details: CampDetails, changes: SkyChange[]): Promise<CampListing | null> {
    // On the calendar's clock right away, as it's only saved for now
    const today = new Date();
    const sky = changes.reduce(
      (sky, change) => changeSky(sky, change, today.getTime(), today),
      openSky(today.getTime(), today),
    );
    const stored = await this.store?.create(account, details, sky);
    return stored ? { ...stored.about, players: 0 } : null;
  }

  /** Those in use. */
  get all() {
    return [this.everyones, ...[...this.open.values()].map(({ camp }) => camp)];
  }

  get players() {
    return this.all.reduce((sum, { shown }) => sum + shown, 0);
  }

  /** For calling as often as positions are sent. */
  move() {
    this.islands.goOn();
    for (const camp of this.all) {
      camp.sendMoves();
      camp.letBite();
    }
  }

  tellPings() {
    for (const camp of this.all) camp.tellPings();
  }

  /** For calling about once a second: time goes on, what's new gets saved, and empty camps close. */
  goOn() {
    for (const camp of this.all) camp.goOn();
    void this.everyonesKeeper?.update();
    const now = this.now();
    for (const [code, one] of this.open) {
      void one.keeper.update();
      if (one.camp.size > 0 || this.islands.wantedAt(one.camp)) one.lastUsed = now;
      else if (now - one.lastUsed > LINGERS && one.keeper.isSaved) this.open.delete(code);
    }
    for (const [browser, { at }] of this.lost) if (now - at >= KEPT) this.lost.delete(browser);
    for (const [before, { id, code }] of this.former) {
      const isUsed = this.open.get(code)?.camp.size || this.lost.values().some((one) => one.id === id);
      if (!isUsed) this.former.delete(before);
    }
  }
}
