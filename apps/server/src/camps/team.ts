import {
  MOST_CAMP_MODERATORS,
  type CampEdit,
  type CampHistoryAnswer,
  type CampModerator,
  type CampRank,
  type PickResult,
  type ServerEvent,
} from '@pawfire/shared';

import type { Camp } from './camp';
import type { CampHistory } from './camp-history';
import type { CampStore } from './camp-store';
import type { Camps } from './camps';

/** A camp that someone looks after, by its id in the database, and what they are there. */
export interface Place {
  id: string;
  camp: Camp;
  rank: CampRank;
}

/** What the team needs to know about who plays. */
export interface Players {
  at(camp: Camp, player: string): { visitor: { id: string } | null } | null;
  /** Everyone with that account, at a camp or in the menu. */
  playing(account: string): { player: string; camp?: Camp; send: (event: ServerEvent) => void }[];
  /** Someone has changed everyone's camp. */
  noteEdits(player: string | null, edits: CampEdit[]): void;
}

/** How often what's long over is deleted, in ms. */
const CLEAN = 60 * 60_000;
/** How many new codes a camp can get until then. */
export const MOST_CODES = 5;

/** Whom owners pick to help with their camps, and what all of them did there. */
export class Team {
  private cleanAt = 0;
  /** How many new codes camps got since then, by their ids. */
  private codes = new Map<string, number>();
  /** Those that are about to get one. */
  private recoding = new Map<string, Promise<string | null>>();
  /** Hears that a camp has another code. */
  onRecoded: (camp: Camp) => void = () => {};

  constructor(
    private camps: Camps,
    private store: CampStore,
    readonly history: CampHistory,
    private players: Players,
  ) {
    camps.onEdit = (id, { player, account }, edits) => {
      if (id === null) players.noteEdits(player, edits);
      else if (account !== null) void history.add(id, { action: 'edit', by: account, edits });
    };
  }

  /** For calling about once a second. */
  goOn(now = Date.now()) {
    if (now < this.cleanAt) return;
    this.cleanAt = now + CLEAN;
    this.codes.clear();
    this.history.clean().catch((error: unknown) => console.error('Deleting what is long over:', error));
  }

  /** The camp someone means, which has to be theirs or one they help with. Their own without a code. */
  placeOf(account: string, code: string | null): Promise<Place | null> {
    return this.camps.lookedAfterBy(account, code);
  }

  /**
   * The owner wants another code for their camp instead of the one they see, which is gone then. If it isn't that one anymore, as they
   * pressed twice or on another device, they get the one it has. Null if it's not up to them.
   */
  async recode(by: string, { id, camp, rank }: Place, seen: unknown): Promise<string | 'too often' | null> {
    if (rank !== 'owner') return null;
    const running = this.recoding.get(id);
    if (running) return running;
    if (seen !== camp.about.code) return camp.about.code;
    if ((this.codes.get(id) ?? 0) >= MOST_CODES) return 'too often';
    const recoding = this.camps.recode(camp).finally(() => this.recoding.delete(id));
    this.recoding.set(id, recoding);
    const code = await recoding;
    if (code === null) return null;
    this.codes.set(id, (this.codes.get(id) ?? 0) + 1);
    void this.history.add(id, { action: 'new-code', by });
    this.onRecoded(camp);
    return code;
  }

  async campModerators({ id }: Place): Promise<CampModerator[]> {
    return (await this.store.campModerators(id)).map(({ id, name, look }) => ({ id, name, look }));
  }

  /** The owner picks someone who is there. */
  async pickCampModerator(by: string, { id, camp, rank }: Place, player: string): Promise<PickResult> {
    const other = this.players.at(camp, player);
    if (rank !== 'owner' || !other) return 'gone';
    if (!other.visitor) return 'guest';
    const { id: account } = other.visitor;
    if (camp.rankOf(account)) return 'done';
    const added = await this.store.addCampModerator(id, account, MOST_CAMP_MODERATORS);
    if (added === 'full') return 'full';
    // Picked twice at once
    if (added === 'there') return 'done';
    this.change(camp, account, true);
    void this.history.add(id, { action: 'pick-camp-moderator', by, about: { account, name: '', look: null } });
    return 'done';
  }

  /** The owner does without someone, by their id on the list, or their id at the camp if they are there. */
  async dropCampModerator(by: string, place: Place, moderator: string) {
    const there = this.players.at(place.camp, moderator)?.visitor?.id;
    const other = (await this.store.campModerators(place.id)).find(
      ({ id, account }) => id === moderator || account === there,
    );
    if (place.rank !== 'owner' || !other) return false;
    await this.drop(by, place, other.account);
    return true;
  }

  /** Someone doesn't want to help anymore. */
  async resign(account: string, place: Place) {
    if (place.rank === 'camp-moderator') await this.drop(account, place, account);
  }

  /** The owner doesn't want someone at their camp at all anymore. */
  async forget(owner: string, account: string) {
    const place = await this.placeOf(owner, null);
    if (place?.camp.rankOf(account) === 'camp-moderator') await this.drop(owner, place, account);
  }

  /** An account is gone, and with it what it was at the camps in use. Its own is nobody's then, until everyone has left. */
  forgetAccount(account: string) {
    for (const camp of this.camps.all) {
      const rank = camp.rankOf(account);
      if (rank === 'camp-moderator') this.change(camp, account, false);
      if (rank === 'owner') for (const helper of camp.giveUp()) this.change(camp, helper, false);
    }
  }

  private async drop(by: string, { id, camp }: Place, account: string) {
    // Asked for twice at once
    if (!(await this.store.removeCampModerator(id, account))) return;
    this.change(camp, account, false);
    void this.history.add(id, { action: 'drop-camp-moderator', by, about: { account, name: '', look: null } });
  }

  /** It counts right away, and they hear about it wherever they are. */
  private change(camp: Camp, account: string, on: boolean) {
    camp.setCampModerator(account, on);
    for (const one of this.players.playing(account))
      one.send({ type: 'camp-moderator', id: one.camp === camp ? one.player : null, on, camp: camp.about.name });
  }

  read({ id }: Place, before: string | null): Promise<CampHistoryAnswer> {
    return this.history.list(id, before);
  }
}
