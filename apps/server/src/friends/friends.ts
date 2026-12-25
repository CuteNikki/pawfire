import type { AskResult, BlockResult, FriendNews, FriendsAnswer, Look, ServerEvent } from '@campfire/shared';

import type { Camp } from '../camps/camp';
import type { FriendStore } from './friend-store';
import { PassingBlocks, type Traces } from './passing-blocks';

/** Someone who plays right now. */
interface Visit extends Traces {
  name: string;
  look: Look;
  camp: Camp;
  send: (event: ServerEvent) => void;
  /** Has them leave, as the camp's owner doesn't want them there. */
  remove: () => void;
}

interface Present extends Visit {
  /** The accounts of everyone who has blocked theirs, as the game can't wait for the database. */
  blockers: Set<string>;
}

/** How long someone has to be away for their friends to hear that they're back, in ms. */
const AWAY = 5 * 60_000;

/** Whether anyone can go to a camp. */
const isOpen = ({ about }: Camp) => about.code === null || about.isPublic;

/** Who is friends with whom, and where they are. */
export class Friends {
  /** By their ids at the camps. The last one of an account is where they are, as they may be on their way. */
  private visits = new Map<string, Present>();
  /** When accounts were last here. */
  private left = new Map<string, number>();
  /** The camps people have invited their friends to, by the accounts of both. They count for as long as they stay there. */
  private invites = new Map<string, Camp>();
  private passing: PassingBlocks;
  /** Hears whom an account has blocked. */
  onBlocked: (account: string, other: string) => void = () => {};
  /** Whether someone is in an account's party, or has been invited to it. */
  isInParty: (account: string, other: string) => boolean = () => false;

  constructor(
    private store: FriendStore,
    private now: () => number = () => performance.now(),
  ) {
    this.passing = new PassingBlocks(now);
  }

  where(account: string) {
    return this.visits
      .values()
      .filter((visit) => visit.account === account)
      .toArray()
      .at(-1);
  }

  /** Someone's id at the camp that `account` is at. */
  meets(account: string, other: string) {
    const camp = this.where(account)?.camp;
    if (!camp) return null;
    for (const [player, visit] of this.visits) if (visit.account === other && visit.camp === camp) return player;
    return null;
  }

  private tell(account: string, news: FriendNews | null) {
    this.where(account)?.send({ type: 'friends', news });
  }

  /** Someone came to a camp. */
  async enter(visit: Visit) {
    const { player, account } = visit;
    const wasHere = account !== null && this.where(account) !== undefined;
    const present = { ...visit, blockers: new Set<string>() };
    this.visits.set(player, present);
    if (account !== null) for (const blocker of await this.store.blockersOf(account)) present.blockers.add(blocker);
    this.warn(present);
    if (account === null) return;
    const isBack = !wasHere && this.now() - (this.left.get(account) ?? -Infinity) > AWAY;
    this.left.delete(account);
    await this.tellOthers(account, isBack ? { kind: 'online', name: visit.name } : null);
    this.tell(account, null);
  }

  /** Those at the camp who have blocked someone hear that they came, to not hear anything else from them. */
  private warn(visit: Present) {
    const others = new Set<string>();
    for (const other of this.visits.values())
      if (other.account !== null && other.camp === visit.camp && this.hasBlocked(other, visit))
        others.add(other.account);
    for (const other of others) this.tell(other, null);
  }

  private hasBlocked({ account }: Present, other: Present) {
    return account !== null && (other.blockers.has(account) || this.passing.has(account, other));
  }

  /** Whether one of two players has blocked the other, so that they can't pat or hug each other. */
  areApart(player: string, to: string) {
    const [one, other] = [this.visits.get(player), this.visits.get(to)];
    return one !== undefined && other !== undefined && (this.hasBlocked(one, other) || this.hasBlocked(other, one));
  }

  /** Someone left a camp, maybe for another one. */
  async leave(player: string) {
    const visit = this.visits.get(player);
    if (!visit) return;
    this.visits.delete(player);
    const { account, camp } = visit;
    if (account === null) return;
    if (!this.where(account)) this.left.set(account, this.now());
    if (this.where(account)?.camp !== camp) {
      for (const [who, where] of this.invites) if (who.startsWith(account) && where === camp) this.invites.delete(who);
    }
    await this.tellOthers(account, null);
  }

  /** Friends hear where someone is now, and those at the same camp who it is. */
  private async tellOthers(account: string, news: FriendNews | null) {
    // Nobody to tell, so there's nothing to look up
    if (!this.visits.values().some((visit) => visit.account !== null && visit.account !== account)) return;
    for (const { account: other, kind } of await this.store.of(account)) {
      const isHere = this.meets(other, account) !== null;
      // They see anyone who comes in
      if (kind === 'friend') this.tell(other, isHere ? null : news);
      else if (isHere) this.tell(other, null);
    }
  }

  async of(account: string): Promise<FriendsAnswer> {
    const answer: FriendsAnswer = { friends: [], asking: [], asked: [], blocked: [], unheard: {} };
    /** The blocks by whose account is blocked. */
    const blocks = new Map<string, string>();
    for (const { id, account: other, name, look, kind } of await this.store.of(account)) {
      const one = { id, name, look, player: this.meets(account, other) };
      if (kind === 'blocked') {
        blocks.set(other, id);
        answer.blocked.push({ ...one, isGuest: false });
      }
      if (kind === 'asking' || kind === 'asked') answer[kind].push(one);
      if (kind !== 'friend') continue;
      const camp = this.where(other)?.camp;
      const invites = camp !== undefined && this.invites.get(other + account) === camp;
      const shown = camp && (invites || one.player || isOpen(camp)) ? camp.about : null;
      answer.friends.push({
        ...one,
        isOnline: camp !== undefined,
        camp: shown && { code: shown.code, name: shown.name },
        invites,
        inParty: this.isInParty(account, other),
      });
    }
    for (const { id, name, look, player } of this.passing.guestsOf(account))
      answer.blocked.push({ id, name, look, player: this.visits.has(player) ? player : null, isGuest: true });
    const camp = this.where(account)?.camp;
    for (const visit of this.visits.values()) {
      if (visit.camp !== camp) continue;
      const passing = this.passing.find(account, visit);
      // As a guest, they are still whose account it was
      const id = blocks.get(visit.account ?? '') ?? (passing?.account ? blocks.get(passing.account) : passing?.id);
      if (id) answer.unheard[visit.player] = id;
    }
    answer.friends.sort((a, b) => Number(b.isOnline) - Number(a.isOnline) || a.name.localeCompare(b.name));
    return answer;
  }

  /** Asks someone who is at the same camp. */
  async ask(account: string, player: string): Promise<AskResult> {
    const me = this.where(account);
    const other = this.visits.get(player);
    if (!me || other?.camp !== me.camp) return 'gone';
    if (other.account === null) return 'guest';
    // Themselves, in another window
    if (other.account === account) return 'already';
    const { result, heard } = await this.store.ask(account, other.account, this.passing.has(other.account, me));
    if (heard) this.tell(other.account, { kind: result === 'friends' ? 'accepted' : 'asked', name: me.name });
    return result;
  }

  /** Whether they were still asking. */
  async accept(account: string, id: string) {
    const other = await this.store.accept(account, id);
    if (other) this.tell(other, { kind: 'accepted', name: await this.nameOf(account) });
    return other !== null;
  }

  async drop(account: string, id: string) {
    const other = await this.store.drop(account, id);
    if (!other) return;
    for (const pair of [account + other, other + account]) this.invites.delete(pair);
    this.tell(other, null);
  }

  /** A friend's account, by the id of the friendship. */
  async friendOf(account: string, id: string) {
    const ties = await this.store.of(account);
    return ties.find((one) => one.id === id && one.kind === 'friend')?.account ?? null;
  }

  /** Invites a friend to the camp someone is at. False if one of them isn't there anymore. */
  async invite(account: string, id: string) {
    const me = this.where(account);
    const friend = await this.friendOf(account, id);
    if (!me || !friend || !this.where(friend)) return false;
    this.invites.set(account + friend, me.camp);
    this.tell(friend, { kind: 'invited', name: me.name, camp: me.camp.about.name });
    return true;
  }

  /** Whether someone can't come to a camp because of its owner. */
  async isUnwanted(who: Traces & Pick<Visit, 'name' | 'look'>, { ownedBy }: Camp) {
    if (ownedBy === null) return false;
    if (who.account !== null && (await this.store.isBlocked(ownedBy, who.account))) {
      // They may try again as a guest
      this.passing.add(ownedBy, who, this.visits.values());
      return true;
    }
    return this.passing.has(ownedBy, who);
  }

  /** Blocks someone at the same camp. */
  async block(account: string, player: string): Promise<BlockResult> {
    const camp = this.where(account)?.camp;
    const other = this.visits.get(player);
    if (!camp || other?.camp !== camp || other.account === account) return 'gone';
    if (other.account !== null) {
      await this.blockAccount(account, other.account);
      return 'blocked';
    }
    this.passing.add(account, other, this.visits.values());
    this.sendAway(account);
    return 'guest';
  }

  /** Blocks a friend, or someone who asks to be one. False if they are neither. */
  async blockTie(account: string, id: string) {
    const other = (await this.store.of(account)).find((one) => one.id === id);
    if (other) await this.blockAccount(account, other.account);
    return other !== undefined;
  }

  private async blockAccount(account: string, other: string) {
    await this.store.block(account, other);
    for (const pair of [account + other, other + account]) this.invites.delete(pair);
    for (const visit of this.visits.values()) {
      if (visit.account !== other) continue;
      visit.blockers.add(account);
      this.passing.add(account, visit, this.visits.values());
    }
    this.sendAway(account);
    this.tell(other, null);
    this.onBlocked(account, other);
  }

  /** Has everyone leave someone's camp whom they have just blocked. */
  private sendAway(account: string) {
    for (const visit of this.visits.values())
      if (visit.camp.isOwnedBy(account) && this.passing.has(account, visit)) visit.remove();
  }

  async unblock(account: string, id: string) {
    if (this.passing.remove(account, id)) return;
    const other = await this.store.unblock(account, id);
    if (!other) return;
    this.passing.forgive(account, other);
    for (const visit of this.visits.values()) if (visit.account === other) visit.blockers.delete(account);
  }

  private async nameOf(account: string) {
    return this.where(account)?.name ?? (await this.store.nameOf(account));
  }
}
