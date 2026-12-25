import {
  PARTY_SIZE,
  type Look,
  type Party,
  type PartyInviteResult,
  type PartyJoinResult,
  type PartyMember,
  type PartyNews,
  type ServerEvent,
} from '@campfire/shared';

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
  /** Since when they aren't playing, or null while they are. */
  awaySince: number | null;
  chats: RateLimit;
}

interface Group {
  id: string;
  /** The first one leads. */
  members: Member[];
  /** Who has been invited, by their account, and by which account. */
  invited: Map<string, { name: string; by: string }>;
  /** Where the leader took everyone last. */
  camp: Camp | null;
}

/** Gives someone what they need to talk to their party, if there's voice chat. */
export type GiveVoice = (party: string, member: string, send: (event: ServerEvent) => void) => void;

/** How long someone who stopped playing keeps their place, in ms, such as while their page reloads. */
const PLACE_KEPT = 2 * 60_000;

/** Players who stay together, wherever they are. Only for as long as they play, so they're only kept in memory. */
export class Parties {
  private groups = new Set<Group>();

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

  private describe({ id, members, invited }: Group, me: Member): Party {
    return {
      id,
      you: me.id,
      leader: members[0]?.id ?? '',
      comesAlong: me.comesAlong,
      waiting: [...invited].map(([account, { name }]) => ({ name, player: this.friends.meets(me.account, account) })),
      members: members.map((member): PartyMember => {
        const { about } = this.friends.campSeen(me.account, member.account) ?? {};
        const player = member === me ? null : this.friends.meets(me.account, member.account);
        return {
          id: member.id,
          name: member.name,
          look: member.look,
          player,
          isOnline: this.friends.where(member.account) !== undefined,
          camp: about ? { code: about.code, name: about.name } : null,
        };
      }),
    };
  }

  private tell(account: string, news: PartyNews | null = null) {
    const visit = this.friends.where(account);
    if (!visit) return;
    const mine = this.groupOf(account);
    const invites = [...this.groups].flatMap(({ id, members, invited }) => {
      const by = members.find((member) => member.account === invited.get(account)?.by);
      return by ? [{ id, name: by.name, look: by.look }] : [];
    });
    visit.send({ type: 'party', party: mine && this.describe(mine.group, mine.me), invites, news });
  }

  private tellAll({ members }: Group, news: PartyNews | null = null, except?: string) {
    for (const { account } of members) this.tell(account, account === except ? null : news);
  }

  private give({ id }: Group, member: Member) {
    const visit = this.friends.where(member.account);
    if (visit) this.giveVoice(id, member.id, visit.send);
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
    this.tellAll(group);
    if (group.members[0] !== me || group.camp === visit.camp) return;
    group.camp = visit.camp;
    this.call(group);
  }

  /** Someone left a camp, maybe for another one. */
  leave(account: string) {
    const mine = this.groupOf(account);
    if (!mine) return;
    if (!this.friends.where(account)) mine.me.awaySince = this.now();
    this.tellAll(mine.group);
  }

  /** Those who come along follow the leader to where they are. */
  private call({ members }: Group, isAsked = false) {
    const [leader, ...others] = members;
    const to = leader && this.friends.where(leader.account)?.camp;
    if (!to) return;
    const { code, name } = to.about;
    for (const { account, comesAlong } of others) {
      const visit = this.friends.where(account);
      if (!visit || visit.camp === to) continue;
      if (comesAlong) visit.send({ type: 'follow', name: leader.name, camp: { code, name } });
      else if (isAsked) this.tell(account, { kind: 'called', name: leader.name, camp: name });
    }
  }

  /** The leader wants everyone at their camp. False if someone else does. */
  bring(account: string) {
    const mine = this.groupOf(account);
    if (!mine || mine.group.members[0] !== mine.me) return false;
    this.call(mine.group, true);
    return true;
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
      chats: new RateLimit(5, 5000, this.now()),
    };
  }

  /**
   * Invites someone by their id at the camp, or a friend anywhere by the id of the friendship. It begins a party if there's
   * none yet.
   */
  async invite(account: string, id: string): Promise<PartyInviteResult> {
    const neighbor = this.friends.neighbor(account, id);
    if (neighbor && neighbor.account === null) return 'guest';
    const other = neighbor?.account ?? (await this.friends.friendOf(account, id));
    if (other === account) return 'already';
    const visit = other && this.friends.where(other);
    if (!visit || !this.friends.seesOnline(account, other)) return 'gone';
    let group = this.groupOf(account)?.group;
    if (group?.members.some((member) => member.account === other) || group?.invited.has(other)) return 'already';
    // They aren't told about a block
    const isApart = this.friends.areApart(this.friends.where(account)?.player ?? '', visit.player);
    if (isApart || !this.friends.takesPartyInvites(other, account)) return 'closed';
    if (group && group.members.length + group.invited.size >= PARTY_SIZE) return 'full';
    if (!group) {
      const me = this.newMember(account);
      if (!me) return 'gone';
      group = {
        id: crypto.randomUUID(),
        members: [me],
        invited: new Map(),
        camp: this.friends.where(account)?.camp ?? null,
      };
      this.groups.add(group);
      this.give(group, me);
    }
    group.invited.set(other, { name: visit.name, by: account });
    this.tellAll(group);
    const by = group.members.find((member) => member.account === account);
    this.tell(other, { kind: 'invited', name: by?.name ?? '' });
    return 'invited';
  }

  private find(id: string) {
    for (const group of this.groups) if (group.id === id) return group;
    return null;
  }

  /** Says yes to an invitation, and leaves the party they were in. */
  join(account: string, id: string): PartyJoinResult {
    const group = this.find(id);
    const me = this.newMember(account);
    if (!group?.invited.has(account) || !me) return 'gone';
    // Nobody ends up with someone they have blocked
    const player = this.friends.where(account)?.player ?? '';
    const isApart = group.members.some((member) =>
      this.friends.areApart(player, this.friends.where(member.account)?.player ?? ''),
    );
    if (isApart) return 'gone';
    if (group.members.length >= PARTY_SIZE) return 'full';
    group.invited.delete(account);
    this.quit(account);
    group.members.push(me);
    this.give(group, me);
    this.tellAll(group, { kind: 'joined', name: me.name }, account);
    return 'joined';
  }

  decline(account: string, id: string) {
    const group = this.find(id);
    const invited = group?.invited.get(account);
    if (!group || !invited) return;
    group.invited.delete(account);
    this.tell(account);
    this.tell(invited.by, { kind: 'declined', name: invited.name });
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
    group.camp = this.friends.where(other.account)?.camp ?? null;
    this.tellAll(group, { kind: 'promoted', name: other.name });
    return true;
  }

  /** Someone writes to their party. */
  say(account: string, text: string) {
    const mine = this.groupOf(account);
    if (!mine?.me.chats.take(this.now())) return;
    const { id, name } = mine.me;
    for (const member of mine.group.members)
      this.friends.where(member.account)?.send({ type: 'party-chat', id, name, text });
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
    // Whoever leads next has everyone where they are
    const [next] = group.members;
    if (led && next) group.camp = this.friends.where(next.account)?.camp ?? null;
    this.tell(member.account, kind === 'removed' ? { kind, name: '' } : null);
    this.tellAll(group, { kind: 'left', name: member.name });
    this.endIfAlone(group);
  }

  /** There's no party with only one, unless someone may still come. */
  private endIfAlone(group: Group) {
    if (group.members.length > 1 || group.invited.size) return;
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
