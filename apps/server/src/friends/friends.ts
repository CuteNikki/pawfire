import {
  CHATS,
  DEFAULT_PRIVACY,
  type AskResult,
  type BlockResult,
  type FriendNews,
  type FriendsAnswer,
  type Look,
  type MuteResult,
  type Privacy,
  type Senders,
  type ServerEvent,
} from '@pawfire/shared';

import type { Camp } from '../camps/camp';
import { RateLimit } from '../rate-limit';
import type { FriendStore } from './friend-store';
import { guestOf, isGuest } from './guests';
import { PassingBlocks, type Traces } from './passing-blocks';

/** Someone who has the game open right now. */
interface Visit extends Traces {
  name: string;
  look: Look;
  /** Null while they are in the menu that the game opens with. */
  camp: Camp | null;
  send: (event: ServerEvent) => void;
  /** Has them leave, as the camp's owner doesn't want them there. */
  remove: () => void;
  /** Whether nobody sees them right now, as those who look after the game can have it. */
  isHidden?: () => boolean;
  /** Whether they look after the whole game right now. */
  isStaff?: () => boolean;
}

interface Present extends Visit {
  /** Their account, or what they go by as a guest. */
  who: string | null;
  /** The accounts of everyone who has blocked theirs, as the game can't wait for the database. */
  blockers: Set<string>;
  /** How much they can write to friends. */
  chats: RateLimit;
  /** Whether nobody saw them when the others last heard about it. */
  wasHidden: boolean;
}

/** What the game has to know about someone without waiting for the database. */
interface Known {
  privacy: Privacy;
  /** The accounts of their friends. */
  friends: Set<string>;
  /** The accounts of those whose voice they don't want to hear. */
  muted: Set<string>;
}

/** How long someone has to be away for their friends to hear that they're back, in ms. */
const AWAY = 5 * 60_000;

/** Whether anyone can go to a camp. */
const isOpen = ({ about }: Camp) => about.code === null || about.isPublic;

/** Who is friends with whom, and where they are. */
export class Friends {
  /** By their ids at the camps, or in the menu. */
  private visits = new Map<string, Present>();
  /** By who they are, for as long as they play. */
  private known = new Map<string, Known>();
  /** When accounts were last here, for as long as that matters. */
  private left = new Map<string, number>();
  /** The camps people have invited their friends to, by the accounts of both. They count for as long as they stay there. */
  private invites = new Map<string, Camp>();
  /** Who has written to whom, by the accounts of both, for the other one to be able to answer someone who is hidden. */
  private wrote = new Set<string>();
  private passing: PassingBlocks;
  /** Hears whom an account has blocked, who may be a guest. */
  onBlocked: (account: string, who: string) => void = () => {};
  /** Hears when others may see more or less of an account than before. */
  onSeen: (account: string) => void = () => {};
  /** Hears that an account vanished at a camp, or can be seen there again. */
  onVanished: (account: string) => void = () => {};
  /** Hears that two accounts are friends now, or not anymore. */
  onTie: (account: string, other: string) => Promise<void> = () => Promise.resolve();
  /** Whether an account looks after the whole game: nobody can block those, but everyone can report them. */
  isStaff: (account: string) => Promise<boolean> = () => Promise.resolve(false);
  /** Whether someone is in an account's party, or has been invited to it. */
  isInParty: (account: string, other: string) => boolean = () => false;
  /** Everyone in someone's party, with the ids they go by there. */
  membersWith: (account: string) => readonly { id: string; account: string }[] = () => [];

  constructor(
    private store: FriendStore,
    private now: () => number = () => performance.now(),
  ) {
    this.passing = new PassingBlocks(now);
  }

  /** Everywhere they have the game open, by their account, or what they go by as a guest. */
  visitsOf(who: string) {
    return this.visits
      .values()
      .filter((visit) => visit.who === who)
      .toArray();
  }

  /**
   * Where someone is: at the camp they came to last, as they may be on their way, and only in the menu if they aren't at
   * one in another window.
   */
  where(who: string) {
    const visits = this.visitsOf(who);
    return visits.findLast(({ camp }) => camp !== null) ?? visits.at(-1);
  }

  /** Whether someone is only in the menu. */
  isInMenu(who: string) {
    return this.where(who)?.camp === null;
  }

  /** Someone's id at the camp that `account` is at. */
  meets(account: string, other: string) {
    const camp = this.where(account)?.camp;
    if (!camp) return null;
    for (const [player, visit] of this.visits)
      if (visit.who === other && visit.camp === camp && !visit.isHidden?.()) return player;
    return null;
  }

  private tell(account: string, news: FriendNews | null) {
    this.where(account)?.send({ type: 'friends', news });
  }

  /** Someone came to a camp or opened the menu, or changed there who they are. */
  async enter(visit: Visit) {
    const { player, account } = visit;
    const who = account ?? guestOf(visit.browser);
    // Guests have nothing to change about it, and no friends
    if (account === null && who)
      this.known.set(who, { privacy: DEFAULT_PRIVACY, friends: new Set(), muted: new Set() });
    const wasHere = account !== null && this.where(account) !== undefined;
    const present = {
      ...visit,
      who,
      blockers: new Set<string>(),
      // Those who change in the menu who they are can't write more because of that
      chats: this.visits.get(player)?.chats ?? new RateLimit(CHATS.most, CHATS.window, this.now()),
      wasHidden: visit.isHidden?.() === true,
    };
    this.visits.set(player, present);
    if (account !== null) {
      const [blockers] = await Promise.all([this.store.blockersOf(account), this.know(account)]);
      for (const blocker of blockers) present.blockers.add(blocker);
    }
    this.warn(present);
    if (account === null) return;
    const isBack = !wasHere && this.now() - (this.left.get(account) ?? -Infinity) > AWAY;
    this.left.delete(account);
    await this.tellOthers(account, isBack ? { kind: 'online', name: visit.name, look: visit.look } : null);
    this.tell(account, null);
  }

  private async know(account: string) {
    if (this.known.has(account)) return;
    const [privacy, ties, muted] = await Promise.all([
      this.store.privacyOf(account),
      this.store.of(account),
      this.store.mutedBy(account),
    ]);
    // They may have changed it meanwhile, or left
    if (this.known.has(account) || !this.where(account)) return;
    const friends = ties.filter(({ kind }) => kind === 'friend').map((tie) => tie.account);
    this.known.set(account, { privacy, friends: new Set(friends), muted: new Set(muted) });
    this.onSeen(account);
  }

  /** What friends get to see of someone. Nothing before that's known. */
  private seen(account: string) {
    if (this.where(account)?.isHidden?.()) return 'nothing';
    return this.known.get(account)?.privacy.seen ?? 'nothing';
  }

  /** Where `account` sees someone, if they do. */
  campSeen(account: string, other: string) {
    const camp = this.where(other)?.camp;
    if (!camp) return null;
    if (this.isInvited(account, other) || this.meets(account, other) !== null) return camp;
    return this.seen(other) === 'camp' && isOpen(camp) ? camp : null;
  }

  /** Whether someone has invited `account` to the camp they are at. */
  private isInvited(account: string, other: string) {
    const camp = this.where(other)?.camp;
    return Boolean(camp) && this.invites.get(other + account) === camp;
  }

  /** Whether `account` sees that a friend has the game open. */
  seesOnline(account: string, other: string) {
    if (!this.where(other)) return false;
    if (this.seen(other) !== 'nothing' || this.wrote.has(other + account)) return true;
    return this.campSeen(account, other) !== null || this.isInParty(account, other);
  }

  /** What a friend wants to be invited to, and whether they can be written to. Nothing if `account` doesn't see that they are here. */
  private takes(account: string, friend: string) {
    const {
      campInvites = false,
      partyInvites = 'nobody',
      whispers = 'nobody',
    } = (this.seesOnline(account, friend) && this.known.get(friend)?.privacy) || {};
    return { campInvites, partyInvites: partyInvites !== 'nobody', whispers: whispers !== 'nobody' };
  }

  /** Whether someone wants to be invited to parties by an account. */
  takesPartyInvites(account: string, from: string) {
    const known = this.known.get(account);
    return known !== undefined && this.isFrom(known, known.privacy.partyInvites, from);
  }

  private isFrom({ friends }: Known, senders: Senders, from: string | null | undefined) {
    return senders === 'everyone' || (senders === 'friends' && Boolean(from && friends.has(from)));
  }

  /** Whether a player takes whispers from another one. */
  hears(player: string, from: string) {
    const [me, other] = [this.visits.get(player)?.account, this.visits.get(from)?.account];
    const known = me && this.known.get(me);
    return !known || this.isFrom(known, known.privacy.whispers, other);
  }

  async changePrivacy(account: string, changes: Partial<Privacy>) {
    const privacy = await this.store.changePrivacy(account, changes);
    const known = this.known.get(account);
    if (known) known.privacy = privacy;
    if (changes.seen) this.hide(account);
    for (const { account: other, kind } of await this.store.of(account)) if (kind === 'friend') this.tell(other, null);
    this.onSeen(account);
    return privacy;
  }

  /** Someone may have vanished, or can be seen again. */
  async vanish(player: string) {
    const visit = this.visits.get(player);
    const isHidden = visit?.isHidden?.() === true;
    // Whoever only flies or goes on being unseen would be noticed by that
    if (!visit?.account || isHidden === visit.wasHidden) return;
    visit.wasHidden = isHidden;
    this.hide(visit.account);
    if (isHidden) this.uninvite(visit.account, visit.camp);
    this.onVanished(visit.account);
    this.warn(visit);
    // Friends elsewhere only knew if they see where they are
    const isPrivate = (this.known.get(visit.account)?.privacy.seen ?? 'nothing') === 'nothing';
    await this.tellOthers(visit.account, null, isPrivate, visit.camp);
  }

  /** Whoever someone wrote to doesn't see them because of that anymore. */
  private hide(account: string) {
    for (const pair of this.wrote) if (pair.startsWith(account)) this.wrote.delete(pair);
  }

  /** Nobody is invited anymore to a camp by someone who isn't there, or whom nobody sees there. */
  private uninvite(account: string, camp: Camp | null) {
    for (const [who, where] of this.invites) if (who.startsWith(account) && where === camp) this.invites.delete(who);
  }

  /** Whoever was sent out of a camp isn't invited there anymore, or they'd still see its code after the owner got a new one. */
  sentOut(account: string, camp: Camp) {
    for (const [who, where] of this.invites) if (who.endsWith(account) && where === camp) this.invites.delete(who);
  }

  private befriend(account: string, other: string) {
    this.known.get(account)?.friends.add(other);
    this.known.get(other)?.friends.add(account);
  }
  private part(account: string, other: string) {
    this.known.get(account)?.friends.delete(other);
    this.known.get(other)?.friends.delete(account);
    for (const pair of [account + other, other + account]) {
      this.invites.delete(pair);
      this.wrote.delete(pair);
    }
  }

  /** Those at the camp who have blocked or muted someone hear that they came, to not hear anything else from them. */
  private warn(visit: Present) {
    if (!visit.camp || visit.isHidden?.()) return;
    const others = new Set<string>();
    for (const other of this.visits.values())
      if (
        other.account !== null &&
        other.camp === visit.camp &&
        (this.hasBlocked(other, visit) || this.hasMuted(other, visit))
      )
        others.add(other.account);
    for (const other of others) this.tell(other, null);
  }

  private hasBlocked({ account }: Present, other: Present) {
    // It counts again once they don't look after the game anymore
    if (other.isStaff?.()) return false;
    return account !== null && (other.blockers.has(account) || this.passing.has(account, other));
  }

  private hasMuted({ account }: Present, { account: other }: Present) {
    return account !== null && other !== null && this.known.get(account)?.muted.has(other) === true;
  }

  /** Whether one of two players has blocked the other, so that neither can do anything with the other. */
  areApart(player: string, to: string) {
    const [one, other] = [this.visits.get(player), this.visits.get(to)];
    return one !== undefined && other !== undefined && (this.hasBlocked(one, other) || this.hasBlocked(other, one));
  }

  /** For calling every now and then: nobody has to know longer than that when someone was here. */
  goOn() {
    for (const [account, at] of this.left) if (this.now() - at > AWAY) this.left.delete(account);
  }

  /** How many are remembered who left. */
  get gone() {
    return this.left.size;
  }

  /** Someone left a camp, maybe for another one. The camp still has to know whether anyone saw them there. */
  async leave(player: string) {
    const visit = this.visits.get(player);
    if (!visit) return;
    const { account, who, camp } = visit;
    // Only friends whom they wrote to or invited know that they are here
    const friends = account !== null && visit.isHidden?.() ? (this.known.get(account)?.friends ?? []) : null;
    const seers = friends && [...friends].filter((other) => this.seesOnline(other, account ?? ''));
    this.visits.delete(player);
    if (account === null) {
      if (who && !this.where(who)) this.known.delete(who);
      return;
    }
    const isHidden = this.seen(account) === 'nothing';
    if (!this.where(account)) {
      this.left.set(account, this.now());
      this.known.delete(account);
      this.hide(account);
    }
    if (this.where(account)?.camp !== camp) this.uninvite(account, camp);
    if (seers) for (const other of seers) this.tell(other, null);
    else await this.tellOthers(account, null, isHidden, camp);
  }

  /**
   * Friends hear where someone is now, and those at the same camp who it is. If they are hidden, only friends there or
   * at the camp they `left` do.
   */
  private async tellOthers(
    account: string,
    news: FriendNews | null,
    isHidden = this.seen(account) === 'nothing',
    left: Camp | null = null,
  ) {
    // Nobody to tell, so there's nothing to look up
    if (!this.visits.values().some((visit) => visit.account !== null && visit.account !== account)) return;
    for (const { account: other, kind } of await this.store.of(account)) {
      const isHere = this.meets(other, account) !== null;
      // They see anyone who comes in
      if (isHere) this.tell(other, null);
      else if (kind !== 'friend') continue;
      else if (!isHidden) this.tell(other, news);
      else if (left && this.where(other)?.camp === left) this.tell(other, null);
    }
  }

  /** A camp is joined with another code from now on, which those who see a friend there get. Nobody else hears that anything happened. */
  async tellAgain(camp: Camp) {
    const there = new Set<string>();
    for (const visit of this.visits.values())
      if (visit.camp === camp && visit.account !== null) there.add(visit.account);
    const seers = new Set<string>();
    for (const account of there)
      for (const { account: other, kind } of await this.store.of(account))
        if (kind === 'friend' && this.campSeen(other, account) === camp) seers.add(other);
    for (const other of seers) this.tell(other, null);
  }

  async of(account: string): Promise<FriendsAnswer> {
    const answer: FriendsAnswer = { friends: [], asking: [], asked: [], blocked: [], unheard: {}, muted: [] };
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
      const { about } = this.campSeen(account, other) ?? {};
      const takes = this.takes(account, other);
      answer.friends.push({
        ...one,
        isOnline: this.seesOnline(account, other),
        inMenu: this.seesOnline(account, other) && this.isInMenu(other),
        camp: about ? { code: about.code, name: about.name } : null,
        invites: this.isInvited(account, other),
        inParty: this.isInParty(account, other),
        member: this.membersWith(account).find((member) => member.account === other)?.id ?? null,
        takesCampInvites: takes.campInvites,
        takesPartyInvites: takes.partyInvites,
        takesWhispers: takes.whispers,
      });
    }
    for (const { id, name, look, player } of this.passing.guestsOf(account))
      answer.blocked.push({ id, name, look, player: this.visits.has(player) ? player : null, isGuest: true });
    const camp = this.where(account)?.camp;
    const muted = this.known.get(account)?.muted;
    for (const { id, account: other } of this.membersWith(account)) if (muted?.has(other)) answer.muted.push(id);
    for (const visit of this.visits.values()) {
      // Nobody is told the id of someone they don't see
      if (!camp || visit.camp !== camp || visit.isHidden?.()) continue;
      if (visit.account !== null && muted?.has(visit.account)) answer.muted.push(visit.player);
      if (visit.isStaff?.()) continue;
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
    const other = this.neighbor(account, player);
    if (!me?.camp || !other || this.isUnseen(account)) return 'gone';
    if (other.account === null) return 'guest';
    // Themselves, in another window
    if (other.account === account) return 'already';
    const { result, heard } = await this.store.ask(account, other.account, {
      unwanted: this.passing.has(other.account, me),
      closed: this.known.get(other.account)?.privacy.friendRequests === false,
    });
    if (result === 'friends') this.befriend(account, other.account);
    if (heard)
      this.tell(other.account, { kind: result === 'friends' ? 'accepted' : 'asked', name: me.name, look: me.look });
    if (result === 'friends') await this.onTie(account, other.account);
    return result;
  }

  /** Whether they were still asking. */
  async accept(account: string, id: string) {
    const other = await this.store.accept(account, id);
    if (!other) return false;
    this.befriend(account, other);
    const look = this.where(account)?.look ?? null;
    this.tell(other, { kind: 'accepted', name: await this.nameOf(account), look });
    await this.onTie(account, other);
    return true;
  }

  async drop(account: string, id: string) {
    const other = await this.store.drop(account, id);
    if (!other) return;
    this.part(account, other);
    this.tell(other, null);
    await this.onTie(account, other);
  }

  /** A friend's account, by the id of the friendship. */
  async friendOf(account: string, id: string) {
    if (isGuest(account)) return null;
    const ties = await this.store.of(account);
    return ties.find((one) => one.id === id && one.kind === 'friend')?.account ?? null;
  }

  /** The id of the friendship of two accounts, if they are friends. */
  async friendshipOf(account: string, other: string) {
    if (isGuest(account)) return undefined;
    const ties = await this.store.of(account);
    return ties.find((one) => one.account === other && one.kind === 'friend')?.id;
  }

  /** Whether nobody sees someone where they are. What they ask the others for would tell that they are there. */
  isUnseen(account: string) {
    return this.where(account)?.isHidden?.() === true;
  }

  /** Someone at the camp that `account` is at, by their id there. Whoever is unseen is as good as gone, also for those who met them before. */
  neighbor(account: string, player: string) {
    const other = this.visits.get(player);
    return other?.camp && other.camp === this.where(account)?.camp && !other.isHidden?.() ? other : null;
  }

  /** Invites a friend to the camp someone is at. False if one of them isn't there or seen anymore, or they don't want that. */
  async invite(account: string, id: string) {
    const me = this.where(account);
    const friend = await this.friendOf(account, id);
    if (!me?.camp || this.isUnseen(account) || !friend || !this.takes(account, friend).campInvites) return false;
    this.invites.set(account + friend, me.camp);
    this.tell(friend, { kind: 'invited', name: me.name, look: me.look, camp: me.camp.about.name });
    return true;
  }

  /**
   * Someone writes to a friend, by the id of the friendship, wherever the two of them are, also in the menu. Says who got it,
   * by their id there.
   */
  async write(player: string, id: string, text: string) {
    const me = this.visits.get(player);
    if (!me || me.account === null || !me.chats.take(this.now())) return null;
    const friend = await this.friendOf(me.account, id);
    const other = friend && this.seesOnline(me.account, friend) ? this.where(friend) : null;
    if (!friend || !other) {
      me.send({ type: 'friend-missed', friend: id, why: 'away' });
      return null;
    }
    if (!this.takes(me.account, friend).whispers) {
      me.send({ type: 'friend-missed', friend: id, why: 'closed' });
      return null;
    }
    const isFirst = !this.wrote.has(me.account + friend);
    this.wrote.add(me.account + friend);
    // Those who are hidden can be seen by whom they write to
    if (isFirst) this.tell(friend, null);
    other.send({ type: 'friend-chat', friend: id, name: me.name, text, sent: false });
    me.send({ type: 'friend-chat', friend: id, name: other.name, text, sent: true });
    return other.player;
  }

  /** Turns the voice of someone at the same camp or in the same party off for an account, or on again. */
  async setMuted(account: string, id: string, on: boolean): Promise<MuteResult> {
    const neighbor = this.neighbor(account, id);
    const other = neighbor?.account ?? this.membersWith(account).find((member) => member.id === id)?.account;
    if (neighbor?.account === null || (other && isGuest(other))) return 'guest';
    if (!other || other === account) return 'gone';
    await this.store.setMuted(account, other, on);
    const muted = this.known.get(account)?.muted;
    if (on) muted?.add(other);
    else muted?.delete(other);
    return 'done';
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
    const other = this.neighbor(account, player);
    if (!other || other.account === account) return 'gone';
    if (other.account !== null) return this.blockAccount(account, other.account);
    this.passing.add(account, other, this.visits.values());
    this.sendAway(account);
    if (other.who) this.onBlocked(account, other.who);
    return 'guest';
  }

  /** Blocks a friend, or someone who asks to be one. */
  async blockTie(account: string, id: string): Promise<BlockResult> {
    const other = (await this.store.of(account)).find((one) => one.id === id);
    return other ? this.blockAccount(account, other.account) : 'gone';
  }

  private async blockAccount(account: string, other: string) {
    if (await this.isStaff(other)) return 'staff';
    await this.store.block(account, other);
    this.part(account, other);
    for (const visit of this.visits.values()) {
      if (visit.account !== other) continue;
      visit.blockers.add(account);
      this.passing.add(account, visit, this.visits.values());
    }
    this.sendAway(account);
    this.tell(other, null);
    this.onBlocked(account, other);
    return 'blocked';
  }

  /** Has everyone leave someone's camp whom they have just blocked. */
  private sendAway(account: string) {
    for (const visit of this.visits.values())
      if (visit.camp?.isOwnedBy(account) && this.passing.has(account, visit)) visit.remove();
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
