import {
  CHATS,
  PARTY_SIZE,
  type Look,
  type Party,
  type PartyInviteResult,
  type PartyJoinResult,
  type PartyMember,
  type PartyNews,
  type PublicParty,
  type ServerEvent,
} from '@pawfire/shared';

import type { Camp } from '../camps/camp';
import type { Friends } from '../friends/friends';
import { RateLimit } from '../rate-limit';

interface Member {
  /** Only of this party, so that whoever has left it can't use it anymore. */
  id: string;
  account: string;
  name: string;
  look: Look;
  comesAlong: boolean;
  /** Since when they don't have the game open, or null while they do. */
  awaySince: number | null;
  chats: RateLimit;
  /** What they heard last about the party. */
  told: Party | null;
  /** Where the leader has called them, who may go there also if they couldn't see it otherwise. */
  called: Camp | null;
}

interface Group {
  id: string;
  /** The first one leads. */
  members: Member[];
  /** Who has been invited, by their account, and by which account, with the id of their friendship, and as whom they saw that one last. */
  invited: Map<string, { name: string; look: Look; by: string; friend?: string; told?: string | null }>;
  /** The accounts of those the leader took out, who can't come back without an invite. */
  removed: Set<string>;
  /** Whether anyone can join. */
  isPublic: boolean;
  /** Whether someone made it to be there, also with nobody else in it. */
  stays: boolean;
  /** Where the leader took everyone last, or null once they are in the menu, as the others go along wherever they go from there. */
  camp: Camp | null;
}

/** Gives someone what they need to hear their party and talk to it, if there's voice chat. Guests have no account. */
export type GiveVoice = (
  party: string,
  member: string,
  account: string | null,
  send: (event: ServerEvent) => void,
) => void;

/** What the news say about whom they are about. */
const faceOf = (one?: { name: string; look: Look }) => ({ name: one?.name ?? '', look: one?.look ?? null });

/** How many public parties are shown. */
const MOST_SHOWN = 50;
/** How long someone who closed the game keeps their place, in ms, such as while their page reloads. */
const PLACE_KEPT = 2 * 60_000;

/**
 * Players who stay together, wherever they are, also before they go to a camp. Only for as long as they have the game open, so
 * they're only kept in memory. Guests can too: where it says account, that's what they go by instead.
 */
export class Parties {
  private groups = new Set<Group>();
  /** Tells those who come back that the server was started anew, and no party is there from before. */
  private run = crypto.randomUUID();

  constructor(
    private friends: Friends,
    private giveVoice: GiveVoice = () => {},
    private now: () => number = () => performance.now(),
  ) {
    friends.onBlocked = (account, other) => this.separate(account, other);
    friends.onSeen = (account) => {
      const mine = this.groupOf(account);
      if (mine) this.tellAll(mine.group);
    };
    friends.onVanished = (account) => {
      const mine = this.groupOf(account);
      if (!mine) return;
      this.tellSeers(mine.group);
      this.tellInvited(mine.group, account);
    };
    friends.onTie = (account, other) => this.retie(account, other);
    friends.membersWith = (account) => this.groupOf(account)?.group.members ?? [];
    friends.isInParty = (account, other) => {
      const group = this.groupOf(account)?.group;
      return group !== undefined && (group.invited.has(other) || group === this.groupOf(other)?.group);
    };
  }

  private groupOf(account: string) {
    for (const group of this.groups) {
      const me = group.members.find((member) => member.account === account);
      if (me) return { group, me };
    }
    return null;
  }

  private describe({ id, members, invited, isPublic }: Group, me: Member): Party {
    return {
      id,
      you: me.id,
      leader: members[0]?.id ?? '',
      comesAlong: me.comesAlong,
      isPublic,
      waiting: [...invited].map(([account, { name }]) => ({ name, player: this.friends.meets(me.account, account) })),
      members: members.map((member): PartyMember => {
        const { about } = this.friends.campSeen(me.account, member.account) ?? this.calledTo(members, me, member) ?? {};
        const player = member === me ? null : this.friends.meets(me.account, member.account);
        return {
          id: member.id,
          name: member.name,
          look: member.look,
          player,
          isOnline: this.friends.where(member.account) !== undefined,
          inMenu: this.friends.isInMenu(member.account),
          camp: about ? { code: about.code, name: about.name } : null,
        };
      }),
    };
  }

  /** The camp of whoever leads, for those who were called there. Someone hidden looks as if they weren't there. */
  private calledTo([leader]: Member[], me: Member, member: Member) {
    const visit = member === leader ? this.friends.where(member.account) : undefined;
    return visit?.camp && visit.camp === me.called && !visit.isHidden?.() ? visit.camp : null;
  }

  private tell(account: string, news: PartyNews | null = null) {
    const visits = this.friends.visitsOf(account);
    if (!visits.length) return;
    const mine = this.groupOf(account);
    const invites = [...this.groups].flatMap(({ id, members, invited }) => {
      const invite = invited.get(account);
      const by = members.find((member) => member.account === invite?.by);
      if (!invite || !by) return [];
      const player = this.friends.meets(account, by.account);
      invite.told = player;
      return [{ id, name: by.name, look: by.look, player, friend: invite.friend }];
    });
    const party = mine && this.describe(mine.group, mine.me);
    if (mine) mine.me.told = party;
    const event: ServerEvent = { type: 'party', party, invites, news, run: this.run };
    // The menu may be open in another window
    for (const visit of visits) visit.send(event);
  }

  private tellAll({ members }: Group, news: PartyNews | null = null, except?: string) {
    for (const { account } of members) this.tell(account, account === except ? null : news);
  }

  /** Someone vanished or can be seen again, or called the others. Members who see all just as before would notice by hearing of it. */
  private tellSeers(group: Group) {
    for (const member of group.members)
      if (!Bun.deepEquals(member.told, this.describe(group, member))) this.tell(member.account);
  }

  /** A camp is joined with another code from now on, which those get who see someone of their party there. */
  tellAgain() {
    for (const group of this.groups) this.tellSeers(group);
  }

  /** Those someone has invited hear by what id they see them now. */
  private tellInvited({ invited }: Group, account: string) {
    // If that's as before, they'd notice someone who comes or goes unseen
    for (const [other, { by, told }] of invited)
      if (by === account && told !== this.friends.meets(other, account)) this.tell(other);
  }

  /** An invite between two who became friends, or aren't anymore, goes by that from now on. */
  private async retie(account: string, other: string) {
    for (const [one, by] of [
      [account, other],
      [other, account],
    ] as const) {
      const invite = this.groupOf(by)?.group.invited.get(one);
      if (invite?.by !== by) continue;
      invite.friend = await this.friends.friendshipOf(one, by);
      this.tell(one);
    }
  }

  /** They only talk while they are at a camp. */
  private give({ id }: Group, member: Member) {
    const visit = this.friends.where(member.account);
    if (visit?.camp) this.giveVoice(id, member.id, visit.account, visit.send);
  }

  /** Someone goes by another id from now on, so that nobody listens to the one before. */
  renew(account: string) {
    const mine = this.groupOf(account);
    if (!mine) return;
    mine.me.id = crypto.randomUUID();
    this.give(mine.group, mine.me);
    this.tellAll(mine.group);
  }

  /** Where someone talks to their party, for those who are in it as well. */
  sharedWith(account: string, other: string) {
    const mine = this.groupOf(account);
    const there = mine?.group.members.some((member) => member.account === other);
    return mine && there ? { party: mine.group.id, member: mine.me.id } : null;
  }

  /** Whether someone has the game open. */
  isThere(account: string) {
    return this.friends.where(account) !== undefined;
  }

  /** Someone came to a camp. */
  enter(account: string) {
    const mine = this.groupOf(account);
    if (!mine) {
      this.tell(account);
      return;
    }
    const { group, me } = mine;
    const visit = this.friends.where(account);
    if (!visit) return;
    Object.assign(me, { name: visit.name, look: visit.look, awaySince: null });
    this.give(group, me);
    if (group.members[0] === me && group.camp !== visit.camp) {
      group.camp = visit.camp;
      this.call(group);
    }
    this.tellAll(group);
    this.tellInvited(group, account);
  }

  /** Someone opened the menu, or changed there who they are. */
  wait(account: string) {
    const mine = this.groupOf(account);
    const visit = this.friends.where(account);
    // They may be at a camp in another window
    if (!mine || !visit || visit.camp) {
      this.tell(account);
      return;
    }
    const { group, me } = mine;
    Object.assign(me, { name: visit.name, look: visit.look, awaySince: null });
    if (group.members[0] === me) group.camp = null;
    this.tellAll(group);
    this.tellInvited(group, account);
  }

  /** Someone left a camp, maybe for another one, or closed the menu. */
  leave(account: string) {
    const mine = this.groupOf(account);
    if (!mine) return;
    if (!this.friends.where(account)) mine.me.awaySince = this.now();
    // The menu may have been open before this
    if (this.friends.isInMenu(account) && mine.group.members[0] === mine.me) mine.group.camp = null;
    this.tellAll(mine.group);
    this.tellInvited(mine.group, account);
  }

  /** Those who come along follow the leader to where they are, but not to where the leader is without being seen. */
  private call({ members }: Group, isAsked = false) {
    const [leader, ...others] = members;
    const at = leader && this.friends.where(leader.account);
    const to = at?.camp;
    if (!leader || !to || at.isHidden?.()) return false;
    const { code, name } = to.about;
    for (const member of others) {
      const { account, comesAlong } = member;
      const visit = this.friends.where(account);
      member.called = visit && (comesAlong || isAsked) ? to : null;
      if (!visit || visit.camp === to) continue;
      if (comesAlong) visit.send({ type: 'follow', name: leader.name, look: leader.look, camp: { code, name } });
      else if (isAsked) this.tell(account, { kind: 'called', ...faceOf(leader), camp: name });
    }
    return true;
  }

  /** Whoever was sent out of a camp was only called there until then. */
  sentOut(account: string, camp: Camp) {
    const me = this.groupOf(account)?.me;
    if (me?.called === camp) me.called = null;
  }

  /** The party that an account leads, if it does. */
  private ledBy(account: string) {
    const group = this.groupOf(account)?.group;
    return group?.members[0]?.account === account ? group : null;
  }

  /** The leader wants everyone at their camp. False if someone else leads, or nobody can see the leader there. */
  bring(account: string) {
    const group = this.ledBy(account);
    if (!group || !this.call(group, true)) return false;
    this.tellSeers(group);
    return true;
  }

  /** The leader lets anyone join, or only those with an invite. */
  setPublic(account: string, isPublic: boolean) {
    const group = this.ledBy(account);
    if (!group) return false;
    if (group.isPublic === isPublic) return true;
    group.isPublic = isPublic;
    // It would be gone at once if they are the only one
    group.stays = true;
    this.tellAll(group, { kind: isPublic ? 'public' : 'private', ...faceOf(group.members[0]) });
    return true;
  }

  /** The leader ends it for everyone. */
  end(account: string) {
    const group = this.ledBy(account);
    if (!group) return false;
    this.groups.delete(group);
    const leader = faceOf(group.members[0]);
    for (const member of group.members) this.tell(member.account, { kind: 'ended', ...leader });
    for (const other of group.invited.keys()) this.tell(other);
    return true;
  }

  /** Those that `account` can join without an invite, the biggest first. */
  listFor(account: string): PublicParty[] {
    const { group: mine } = this.groupOf(account) ?? {};
    return [...this.groups]
      .filter((group) => group !== mine && group.isPublic && this.canJoin(group, account))
      .filter(({ members }) => members.length < PARTY_SIZE)
      .toSorted((a, b) => b.members.length - a.members.length)
      .slice(0, MOST_SHOWN)
      .flatMap(({ id, members }) => {
        const [leader] = members;
        return leader ? [{ id, name: leader.name, look: leader.look, size: members.length }] : [];
      });
  }

  /** Whether someone is invited, or needs no invite. Nobody ends up with someone they have blocked. */
  private canJoin({ members, invited, removed, isPublic }: Group, account: string) {
    if (!invited.has(account) && (!isPublic || removed.has(account))) return false;
    const player = this.friends.where(account)?.player ?? '';
    return !members.some((member) => this.friends.areApart(player, this.friends.where(member.account)?.player ?? ''));
  }

  /** Begins a party. False if they are in one already. */
  create(account: string) {
    if (this.groupOf(account)) return false;
    const group = this.begin(account);
    if (!group) return false;
    group.stays = true;
    this.tell(account);
    return true;
  }

  private begin(account: string) {
    const me = this.newMember(account);
    if (!me) return null;
    const group: Group = {
      id: crypto.randomUUID(),
      members: [me],
      invited: new Map(),
      removed: new Set(),
      isPublic: false,
      stays: false,
      camp: this.friends.where(account)?.camp ?? null,
    };
    this.groups.add(group);
    this.give(group, me);
    return group;
  }

  setComesAlong(account: string, comesAlong: boolean) {
    const mine = this.groupOf(account);
    if (!mine) return false;
    mine.me.comesAlong = comesAlong;
    this.tell(account);
    return true;
  }

  private newMember(account: string): Member | null {
    const visit = this.friends.where(account);
    if (!visit) return null;
    const { name, look } = visit;
    return {
      id: crypto.randomUUID(),
      account,
      name,
      look,
      comesAlong: true,
      awaySince: null,
      chats: new RateLimit(CHATS.most, CHATS.window, this.now()),
      told: null,
      called: null,
    };
  }

  /** Someone's account, by their id at the camp or that of a friendship. */
  private async accountOf(account: string, id: string) {
    return this.friends.neighbor(account, id)?.who ?? (await this.friends.friendOf(account, id));
  }

  /**
   * Invites someone by their id at the camp, or a friend anywhere by the id of the friendship. It begins a party if there's
   * none yet. Not from someone whom nobody sees where they are.
   */
  async invite(account: string, id: string): Promise<PartyInviteResult> {
    if (this.friends.isUnseen(account)) return 'gone';
    const other = await this.accountOf(account, id);
    if (other === account) return 'already';
    const friend = other ? await this.friends.friendshipOf(account, other) : undefined;
    const visit = other && this.friends.where(other);
    if (!visit || !this.friends.seesOnline(account, other)) return 'gone';
    let group = this.groupOf(account)?.group;
    if (group?.members.some((member) => member.account === other) || group?.invited.has(other)) return 'already';
    // They aren't told about a block
    const isApart = this.friends.areApart(this.friends.where(account)?.player ?? '', visit.player);
    if (isApart || !this.friends.takesPartyInvites(other, account)) return 'closed';
    if (group && group.members.length + group.invited.size >= PARTY_SIZE) return 'full';
    group ??= this.begin(account) ?? undefined;
    if (!group) return 'gone';
    group.invited.set(other, { name: visit.name, look: visit.look, by: account, friend });
    this.tellAll(group);
    const by = group.members.find((member) => member.account === account);
    this.tell(other, { kind: 'invited', ...faceOf(by) });
    return 'invited';
  }

  private find(id: string) {
    for (const group of this.groups) if (group.id === id) return group;
    return null;
  }

  /** Joins the party that someone at the camp or a friend is in, if it's public or they are invited to it. */
  async joinWith(account: string, id: string): Promise<PartyJoinResult> {
    if (this.friends.isUnseen(account)) return 'gone';
    const other = await this.accountOf(account, id);
    const group = other && this.friends.seesOnline(account, other) ? this.groupOf(other)?.group : undefined;
    return group ? this.join(account, group.id) : 'gone';
  }

  /** Says yes to an invitation or joins a public party, and leaves the party they were in. */
  join(account: string, id: string): PartyJoinResult {
    const group = this.find(id);
    const me = this.newMember(account);
    if (!group || !me || group === this.groupOf(account)?.group || !this.canJoin(group, account)) return 'gone';
    if (group.members.length >= PARTY_SIZE) return 'full';
    group.invited.delete(account);
    group.removed.delete(account);
    this.quit(account);
    group.members.push(me);
    this.give(group, me);
    this.tellAll(group, { kind: 'joined', ...faceOf(me) }, account);
    return 'joined';
  }

  decline(account: string, id: string) {
    const group = this.find(id);
    const invited = group?.invited.get(account);
    if (!group || !invited) return;
    group.invited.delete(account);
    this.tell(account);
    this.tell(invited.by, { kind: 'declined', ...faceOf(invited) });
    this.endIfAlone(group);
  }

  /** Someone leaves their party. */
  quit(account: string) {
    const mine = this.groupOf(account);
    if (mine) this.take(mine.group, mine.me, 'left');
  }

  /** The leader has someone else leave. */
  remove(account: string, id: string) {
    const mine = this.groupOf(account);
    const other = mine?.group.members.find((member) => member.id === id);
    if (!mine || !other || other === mine.me || mine.group.members[0] !== mine.me) return false;
    mine.group.removed.add(other.account);
    this.take(mine.group, other, 'removed');
    return true;
  }

  /** The leader has someone else lead. */
  promote(account: string, id: string) {
    const mine = this.groupOf(account);
    const other = mine?.group.members.find((member) => member.id === id);
    if (!mine || !other || other === mine.me || mine.group.members[0] !== mine.me) return false;
    const { group } = mine;
    group.members = [other, ...group.members.filter((member) => member !== other)];
    this.follow(group, other);
    this.tellAll(group, { kind: 'promoted', ...faceOf(other) });
    return true;
  }

  /** Someone writes to their party. They read it where they wrote it, which is where `player` is. */
  say(account: string, text: string, player?: string) {
    const mine = this.groupOf(account);
    if (!mine?.me.chats.take(this.now())) return;
    const { id, name } = mine.me;
    const from = this.friends.visitsOf(account).find((visit) => visit.player === player);
    for (const member of mine.group.members) {
      const visit = (member === mine.me && from) || this.friends.where(member.account);
      visit?.send({ type: 'party-chat', id, name, text });
    }
  }

  /** Whoever leads next has everyone where they are, and hasn't called anyone yet. */
  private follow(group: Group, { account }: Member) {
    group.camp = this.friends.where(account)?.camp ?? null;
    for (const member of group.members) member.called = null;
  }

  private take(group: Group, member: Member, kind: 'left' | 'removed') {
    const led = group.members[0] === member;
    group.members = group.members.filter((one) => one !== member);
    // Nobody is left who asked them
    for (const [other, { by }] of group.invited)
      if (by === member.account) {
        group.invited.delete(other);
        this.tell(other);
      }
    const [next] = group.members;
    if (led && next) this.follow(group, next);
    this.tell(member.account, kind === 'removed' ? { kind, ...faceOf() } : null);
    this.tellAll(group, { kind: 'left', ...faceOf(member) });
    this.endIfAlone(group);
  }

  /** There's no party with only one, unless someone may still come or they want it to be there. */
  private endIfAlone(group: Group) {
    const { members, invited, stays } = group;
    if (members.length > 1 || (members.length === 1 && (invited.size > 0 || stays))) return;
    this.groups.delete(group);
    for (const { account } of group.members) this.tell(account);
  }

  /** Someone has blocked someone else, so they aren't in the same party anymore. */
  private separate(account: string, other: string) {
    for (const group of this.groups) {
      const [me, them] = [account, other].map((one) => group.members.find((member) => member.account === one));
      const isBetween = [
        [account, other],
        [other, account],
      ].some(([one = '', two = '']) => group.invited.get(one)?.by === two && group.invited.delete(one));
      if (me && them) {
        if (group.members[0] === me) this.take(group, them, 'removed');
        else this.take(group, me, 'left');
      } else if (isBetween) {
        for (const one of [account, other]) this.tell(one);
        this.endIfAlone(group);
      }
    }
  }

  /** Takes out those who have been away for too long. Meant to be called every now and then. */
  goOn() {
    const isGone = (since: number | null) => since !== null && this.now() - since > PLACE_KEPT;
    for (const group of this.groups) {
      for (const member of group.members.filter(({ awaySince }) => isGone(awaySince))) this.take(group, member, 'left');
      for (const account of [...group.invited.keys()].filter((one) => !this.friends.where(one))) {
        group.invited.delete(account);
        this.tellAll(group);
        this.endIfAlone(group);
      }
    }
  }
}
