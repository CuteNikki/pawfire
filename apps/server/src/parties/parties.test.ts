import { beforeEach, expect, test } from 'bun:test';

import {
  DEFAULT_PRIVACY,
  PARTY_SIZE,
  randomLook,
  type CampDetails,
  type Privacy,
  type ServerEvent,
} from '@pawfire/shared';

import { Camp } from '../camps/camp';
import type { FriendStore } from '../friends/friend-store';
import { Friends } from '../friends/friends';
import { guestOf } from '../friends/guests';
import { Parties } from './parties';

const details: CampDetails = {
  name: 'Cozy corner',
  isPublic: false,
  accountsOnly: false,
  voice: true,
  size: 4,
  tags: [],
  island: 'medium',
  seed: 3,
};
const clock = { now: 0 };
let friends: Friends;
let parties: Parties;
let voices: string[];
let everyones: Camp;
let hidden: Camp;

/** Whom the stranger has become friends with. */
let strangersFriend: string | null;

/** Everyone but the stranger is friends with everyone, and the friendship goes by the other's name. */
const store = {
  of: async (account: string) =>
    (account === 'stranger'
      ? [strangersFriend].filter((name) => name !== null)
      : [
          'anna',
          'ben',
          'cleo',
          ...Array.from({ length: PARTY_SIZE }, (_, i) => `extra${i}`),
          ...(account === strangersFriend ? ['stranger'] : []),
        ]
    ).map((name) => ({
      id: name,
      account: name,
      name,
      look: null,
      kind: 'friend',
    })),
  blockersOf: async () => [],
  mutedBy: async () => [],
  setMuted: async () => {},
  block: async () => {},
  privacyOf: async () => DEFAULT_PRIVACY,
  // Those who aren't friends yet become it, and the others stop being friends
  ask: async () => {
    strangersFriend = 'anna';
    return { result: 'friends', heard: true };
  },
  drop: async () => {
    strangersFriend = null;
    return 'stranger';
  },
  changePrivacy: async (_: string, changes: Partial<Privacy>) => ({ ...DEFAULT_PRIVACY, ...changes }),
} as unknown as FriendStore;

beforeEach(() => {
  clock.now = 0;
  voices = [];
  strangersFriend = null;
  friends = new Friends(store, () => clock.now);
  parties = new Parties(
    friends,
    (_, member) => void voices.push(member),
    () => clock.now,
  );
  everyones = new Camp(undefined, undefined, undefined, undefined, 'nobody');
  hidden = new Camp(undefined, undefined, undefined, { ...details, code: 'BCDFGH' }, { account: 'anna' });
});

let visits = 0;
/** Goes to a camp, or the menu without one, and leaves where they were before. */
async function go(name: string, camp: Camp | null, before?: { player: string }, isHidden = () => false) {
  const player = `${name}-${visits++}`;
  const inbox: ServerEvent[] = [];
  const entered = friends.enter({
    player,
    account: name,
    browser: null,
    address: null,
    name,
    look: randomLook(),
    camp,
    isHidden,
    send: (event) => void inbox.push(event),
    remove: () => {},
  });
  if (camp) parties.enter(name);
  else parties.wait(name);
  await entered;
  if (before) await quit(name, before);
  const last = () => inbox.findLast((event) => event.type === 'party');
  return {
    player,
    party: () => last()?.party ?? null,
    invites: () => last()?.invites.map((invite) => invite.name),
    /** On which runs of the server they heard about parties. */
    runs: () => new Set(inbox.flatMap((event) => (event.type === 'party' ? [event.run] : []))),
    /** How often they heard about parties. */
    told: () => inbox.filter((event) => event.type === 'party').length,
    inviter: () => last()?.invites.map(({ player, friend }) => ({ player, friend }))[0],
    inviteId: () => last()?.invites[0]?.id ?? '',
    news: () => inbox.flatMap((event) => (event.type === 'party' && event.news ? [event.news.kind] : [])),
    follows: () => inbox.flatMap((event) => (event.type === 'follow' ? [event.camp.code] : [])),
    chats: () => inbox.flatMap((event) => (event.type === 'party-chat' ? [`${event.name}: ${event.text}`] : [])),
  };
}
async function quit(name: string, { player }: { player: string }) {
  await friends.leave(player);
  parties.leave(name);
}
type Visit = Awaited<ReturnType<typeof go>>;
const memberId = (visit: Visit, name: string) => visit.party()?.members.find((one) => one.name === name)?.id ?? '';
const names = (visit: Visit) => visit.party()?.members.map(({ name }) => name) ?? null;

/** Anna leads, and the others are in it. */
async function together(...others: string[]) {
  const anna = await go('anna', everyones);
  const rest: Visit[] = [];
  for (const name of others) {
    const visit = await go(name, everyones);
    expect(await parties.invite('anna', name)).toBe('invited');
    expect(parties.join(name, visit.inviteId())).toBe('joined');
    rest.push(visit);
  }
  return [anna, ...rest] as [Visit, Visit, Visit];
}

test('a friend who is invited can say yes or no', async () => {
  const [anna, ben] = [await go('anna', everyones), await go('ben', everyones)];
  expect(await parties.invite('anna', 'cleo')).toBe('gone');
  expect(anna.party()).toBeNull();
  expect(await parties.invite('anna', 'ben')).toBe('invited');
  expect(await parties.invite('anna', 'ben')).toBe('already');
  expect(anna.party()?.waiting).toMatchObject([{ name: 'ben' }]);
  expect(friends.isInParty('anna', 'ben')).toBe(true);
  expect(friends.isInParty('ben', 'anna')).toBe(false);
  expect(ben.invites()).toEqual(['anna']);
  parties.decline('ben', ben.inviteId());
  // Nobody is left in it
  expect(anna.party()).toBeNull();
  expect(anna.news()).toEqual(['declined']);
  expect(ben.invites()).toEqual([]);

  await parties.invite('anna', 'ben');
  expect(parties.join('ben', ben.inviteId())).toBe('joined');
  for (const visit of [anna, ben]) expect(names(visit)).toEqual(['anna', 'ben']);
  expect(anna.party()?.leader).toBe(memberId(ben, 'anna'));
  expect(ben.party()?.you).toBe(memberId(anna, 'ben'));
  expect(new Set(voices).has(memberId(anna, 'ben'))).toBe(true);
  // Nobody comes in without having been asked
  await go('cleo', everyones);
  expect(parties.join('cleo', anna.party()?.id ?? '')).toBe('gone');
});

test('the leader takes along those who want to', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  parties.setComesAlong('cleo', false);
  const there = await go('anna', hidden, anna);
  expect(ben.follows()).toEqual(['BCDFGH']);
  expect(cleo.follows()).toEqual([]);
  // Nobody else sees where that is
  expect(cleo.party()?.members[0]).toMatchObject({ isOnline: true, camp: null, player: null });
  const benThere = await go('ben', hidden, ben);
  expect(benThere.party()?.members[0]).toMatchObject({ camp: { code: 'BCDFGH' }, player: there.player });
  expect(there.follows()).toEqual([]);

  // Only the leader does, and only when it's somewhere else
  const benBack = await go('ben', everyones, benThere);
  expect(there.follows()).toEqual([]);
  const again = await go('anna', hidden, there);
  expect(benBack.follows()).toEqual([]);
  expect(parties.bring('ben')).toBe(false);
  expect(parties.bring('anna')).toBe(true);
  expect(benBack.follows()).toEqual(['BCDFGH']);
  expect(cleo.follows()).toEqual([]);
  expect(cleo.news()).toContain('called');
  expect(names(again)).toEqual(['anna', 'ben', 'cleo']);
});

test('whoever was called to a private camp sees where that is, for as long as the leader is there', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  const annasCamp = (visit: Visit) => visit.party()?.members.find(({ name }) => name === 'anna')?.camp ?? null;
  const there = { code: 'BCDFGH', name: 'Cozy corner' };
  parties.setComesAlong('cleo', false);
  const ghost = { hidden: false };
  const led = await go('anna', hidden, anna, () => ghost.hidden);
  // Cleo wasn't asked
  expect([annasCamp(ben), annasCamp(cleo)]).toEqual([there, null]);
  parties.bring('anna');
  expect([annasCamp(ben), annasCamp(cleo)]).toEqual([there, there]);
  ghost.hidden = true;
  await friends.vanish(led.player);
  expect([annasCamp(ben), annasCamp(cleo)]).toEqual([null, null]);
  ghost.hidden = false;
  await friends.vanish(led.player);
  expect(annasCamp(cleo)).toEqual(there);

  // Once she comes back there without calling, it's as before for Cleo
  const waiting = await go('anna', null, led);
  expect([annasCamp(ben), annasCamp(cleo)]).toEqual([null, null]);
  const told = cleo.told();
  await go('anna', hidden, waiting);
  expect([annasCamp(ben), annasCamp(cleo)]).toEqual([there, null]);
  expect(cleo.told()).toBeGreaterThan(told);

  // Nor does anyone see that of whoever leads next and hasn't called
  await go('ben', hidden, ben);
  parties.setComesAlong('cleo', true);
  parties.bring('anna');
  expect(annasCamp(cleo)).toEqual(there);
  parties.promote('anna', memberId(cleo, 'ben'));
  expect(cleo.party()?.members.map(({ camp }) => camp)).toEqual([null, null, expect.anything()]);
});

test('a camp with a new code is where those who were called there still find it, and nobody else hears of it', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  const dan = await go('dan', everyones);
  parties.setComesAlong('cleo', false);
  await go('anna', hidden, anna);
  const told = [cleo.told(), dan.told()];
  hidden.recode('CDFGHJ');
  parties.tellAgain();
  const there = ({ party }: Visit) => party()?.members.find(({ name }) => name === 'anna')?.camp;
  expect([there(ben), there(cleo)]).toEqual([{ code: 'CDFGHJ', name: 'Cozy corner' }, null]);
  expect([cleo.told(), dan.told()]).toEqual(told);
});

test('a leader who is somewhere without being seen takes nobody along', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  parties.setComesAlong('cleo', false);
  const ghost = { hidden: true };
  const there = await go('anna', hidden, anna, () => ghost.hidden);
  expect(parties.bring('anna')).toBe(false);
  expect([ben.follows(), cleo.follows()]).toEqual([[], []]);
  expect(cleo.news()).not.toContain('called');
  expect(ben.party()?.members[0]).toMatchObject({ camp: null, player: null });

  // Being seen again there calls nobody by itself
  ghost.hidden = false;
  await friends.vanish(there.player);
  expect(ben.follows()).toEqual([]);
  expect(parties.bring('anna')).toBe(true);
  expect(ben.follows()).toEqual(['BCDFGH']);
  expect(cleo.news()).toContain('called');
});

test('nobody learns from an invite that someone is there without being seen', async () => {
  const [anna, ben] = [await go('anna', everyones), await go('ben', everyones)];
  const ghost = { hidden: true };
  const cleo = await go('cleo', everyones, undefined, () => ghost.hidden);
  await parties.invite('anna', 'ben');
  parties.join('ben', ben.inviteId());
  parties.setPublic('anna', true);
  const told = [anna.told(), ben.told()];
  // Neither as someone at the camp nor as a friend
  for (const id of [anna.player, 'anna']) {
    expect(await parties.invite('cleo', id)).toBe('gone');
    expect(await parties.joinWith('cleo', id)).toBe('gone');
  }
  expect(cleo.party()).toBeNull();
  expect([anna.told(), ben.told()]).toEqual(told);
  ghost.hidden = false;
  expect(await parties.joinWith('cleo', anna.player)).toBe('joined');
});

test('only those in the same party know where the others talk', async () => {
  const [anna, ben] = await together('ben');
  await go('cleo', everyones);
  expect(parties.sharedWith('ben', 'anna')).toMatchObject({ member: memberId(ben, 'ben') });
  expect(parties.sharedWith('anna', 'ben')?.party).toBe(anna.party()?.id ?? 'none');
  expect([parties.sharedWith('ben', 'cleo'), parties.sharedWith('cleo', 'ben')]).toEqual([null, null]);
});

test('someone else can lead, and the leader can take someone out', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  expect(parties.promote('ben', memberId(ben, 'cleo'))).toBe(false);
  expect(parties.remove('ben', memberId(ben, 'cleo'))).toBe(false);
  expect(parties.promote('anna', memberId(anna, 'ben'))).toBe(true);
  expect(names(cleo)).toEqual(['ben', 'anna', 'cleo']);
  expect(cleo.party()?.leader).toBe(memberId(cleo, 'ben'));
  await go('ben', hidden, ben);
  expect(anna.follows()).toEqual(['BCDFGH']);
  expect(parties.remove('ben', memberId(cleo, 'cleo'))).toBe(true);
  expect(cleo.party()).toBeNull();
  expect(cleo.news()).toContain('removed');
  // With only one left it's over
  parties.quit('anna');
  expect(anna.party()).toBeNull();
  expect(parties.promote('ben', '')).toBe(false);
});

test('whoever leads is followed by the next one, and those away keep their place for a while', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  await quit('anna', anna);
  expect(ben.party()?.members[0]).toMatchObject({ name: 'anna', isOnline: false });
  clock.now += 60_000;
  parties.goOn();
  const back = await go('anna', everyones);
  expect(names(back)).toEqual(['anna', 'ben', 'cleo']);
  await quit('anna', back);
  clock.now += 121_000;
  parties.goOn();
  expect(names(cleo)).toEqual(['ben', 'cleo']);
  expect(cleo.party()?.leader).toBe(memberId(cleo, 'ben'));
});

test('only the party reads what is written to it, wherever they are', async () => {
  const [anna, ben] = await together('ben');
  const cleo = await go('cleo', everyones);
  const there = await go('ben', hidden, ben);
  parties.say('ben', 'hello');
  parties.say('cleo', 'let me in');
  expect(anna.chats()).toEqual(['ben: hello']);
  expect(there.chats()).toEqual(['ben: hello']);
  expect(cleo.chats()).toEqual([]);
  for (let i = 0; i < 20; i++) parties.say('ben', 'spam');
  expect(anna.chats().length).toBeLessThan(10);
});

test('a party can write to each other in the menu, and whoever does reads it there', async () => {
  const [anna, ben] = await together('ben');
  const waiting = await go('ben', null, ben);
  parties.say('anna', 'where are you?', anna.player);
  parties.say('ben', 'in the menu', waiting.player);
  expect(anna.chats()).toEqual(['anna: where are you?', 'ben: in the menu']);
  expect(waiting.chats()).toEqual(anna.chats());
  // With the menu still open in another window
  const back = await go('ben', everyones);
  parties.say('ben', 'from there', waiting.player);
  expect([waiting.chats().at(-1), back.chats()]).toEqual(['ben: from there', []]);
});

test('a block ends being in the same party, and invitations', async () => {
  const [anna, ben, cleo] = await together('ben', 'cleo');
  await friends.block('anna', cleo.player);
  expect(names(anna)).toEqual(['anna', 'ben']);
  expect(cleo.party()).toBeNull();
  await parties.invite('ben', 'cleo');
  expect(parties.join('cleo', cleo.inviteId())).toBe('gone');
  // Whoever doesn't lead goes themselves
  await friends.block('ben', anna.player);
  expect(ben.party()).toBeNull();
});

test('there is only room for so many', async () => {
  const anna = await go('anna', everyones);
  for (let i = 0; i < PARTY_SIZE; i++) await go(`extra${i}`, everyones);
  const results = [];
  for (let i = 0; i < PARTY_SIZE; i++) results.push(await parties.invite('anna', `extra${i}`));
  expect(results).toEqual([...Array.from({ length: PARTY_SIZE - 1 }, () => 'invited' as const), 'full']);
  expect(anna.party()?.waiting.length).toBe(PARTY_SIZE - 1);
  parties.quit('anna');
  expect(anna.party()).toBeNull();
});

test('the party only sees where someone is if they want that', async () => {
  const anna = await go('anna', everyones);
  const first = await go('ben', everyones);
  await parties.invite('anna', 'ben');
  parties.join('ben', anna.party()?.id ?? '');
  const ben = () => anna.party()?.members.find(({ name }) => name === 'ben');
  const away = await go('ben', new Camp(undefined, undefined, undefined, undefined, 'nobody'), first);
  expect(ben()?.camp).not.toBeNull();
  await friends.changePrivacy('ben', { seen: 'nothing' });
  // They are in it together, so that much is known
  expect(ben()).toMatchObject({ camp: null, isOnline: true, player: null });
  expect(away.party()?.members).toHaveLength(2);
});

test('nobody is invited who does not want to be, or does not want to be seen', async () => {
  await go('anna', everyones);
  await go('ben', everyones);
  await go('cleo', hidden);
  await friends.changePrivacy('ben', { partyInvites: 'nobody' });
  await friends.changePrivacy('cleo', { seen: 'nothing' });
  expect(await parties.invite('anna', 'ben')).toBe('closed');
  expect(await parties.invite('anna', 'cleo')).toBe('gone');
  expect(friends.isInParty('anna', 'ben')).toBe(false);
});

test('a member who vanishes looks just like one who went to another camp', async () => {
  const [anna, ben] = await together('ben');
  const ghost = { hidden: false };
  const cleo = await go('cleo', everyones, undefined, () => ghost.hidden);
  await parties.invite('anna', 'cleo');
  parties.join('cleo', cleo.inviteId());
  const seen = () => [anna, ben].map((visit) => visit.party()?.members.find(({ name }) => name === 'cleo'));
  expect(seen().map((one) => one?.player)).toEqual([cleo.player, cleo.player]);
  // Being asked to come there tells no more than that either
  expect(await friends.invite('cleo', 'anna')).toBe(true);
  const there = await go('ben', hidden, ben);
  const [before, bensBefore] = [anna.told(), there.told()];
  ghost.hidden = true;
  await friends.vanish(cleo.player);
  const away = { player: null, camp: null, isOnline: true, inMenu: false };
  expect(seen()[0]).toMatchObject(away);
  expect(anna.told()).toBe(before + 1);
  ghost.hidden = false;
  await friends.vanish(cleo.player);
  expect(seen()[0]).toMatchObject({ player: cleo.player });
  // Ben sees from elsewhere where she is, and no more once she's hidden
  expect(there.told()).toBe(bensBefore + 2);
  await go('cleo', hidden, cleo);
  expect(seen()[0]).toMatchObject(away);
});

test('nobody in a party hears that someone vanished whom they do not see anyway', async () => {
  const [anna] = await together('ben');
  const ghost = { hidden: false };
  const cleo = await go('cleo', hidden, undefined, () => ghost.hidden);
  await parties.invite('anna', 'cleo');
  parties.join('cleo', cleo.inviteId());
  const before = anna.told();
  for (const hidden of [true, false]) {
    ghost.hidden = hidden;
    await friends.vanish(cleo.player);
  }
  expect(anna.told()).toBe(before);
});

test('an invite says who of those with the same name it is from', async () => {
  const [anna, ben] = [await go('anna', everyones), await go('ben', everyones)];
  const stranger = await go('stranger', everyones);
  await parties.invite('ben', anna.player);
  expect(anna.inviter()).toEqual({ player: ben.player, friend: 'anna' });
  await go('ben', null, ben);
  expect(anna.inviter()).toEqual({ player: null, friend: 'anna' });
  parties.decline('anna', anna.inviteId());
  await parties.invite('stranger', anna.player);
  expect(anna.inviter()).toEqual({ player: stranger.player, friend: undefined });
});

test('an invite goes by the one it is from, whether they are seen or not', async () => {
  const [anna, ben] = [await go('anna', everyones), await go('ben', everyones)];
  const ghost = { hidden: false };
  const stranger = await go('stranger', everyones, undefined, () => ghost.hidden);
  await parties.invite('stranger', anna.player);
  expect(anna.inviter()).toEqual({ player: stranger.player, friend: undefined });
  const bens = ben.told();
  for (const hidden of [true, false]) {
    ghost.hidden = hidden;
    await friends.vanish(stranger.player);
    expect(anna.inviter()).toEqual({ player: hidden ? null : stranger.player, friend: undefined });
  }
  // Neither do they hear that someone comes or goes whom they don't see
  ghost.hidden = true;
  await friends.vanish(stranger.player);
  const before = anna.told();
  const again = await go('stranger', everyones, stranger, () => ghost.hidden);
  await quit('stranger', again);
  expect(anna.told()).toBe(before);
  // Nobody else hears that they are back, nor someone who isn't invited by them
  expect(ben.told()).toBe(bens);
  const annas = anna.told();
  await friends.vanish(ben.player);
  expect(anna.told()).toBe(annas);
});

test('an invite goes by the friendship as soon as there is one, and not for longer', async () => {
  const [anna, stranger] = [await go('anna', everyones), await go('stranger', everyones)];
  await parties.invite('stranger', anna.player);
  expect(anna.inviter()).toEqual({ player: stranger.player, friend: undefined });
  expect(await friends.ask('anna', stranger.player)).toBe('friends');
  expect(anna.inviter()).toEqual({ player: stranger.player, friend: 'stranger' });
  await friends.drop('anna', 'stranger');
  expect(anna.inviter()).toEqual({ player: stranger.player, friend: undefined });
});

test('anyone at the same camp can be invited, friend or not', async () => {
  const anna = await go('anna', everyones);
  const stranger = await go('stranger', everyones);
  expect(await parties.invite('stranger', anna.player)).toBe('invited');
  expect(stranger.party()?.waiting).toEqual([{ name: 'anna', player: anna.player }]);
  expect(anna.invites()).toEqual(['stranger']);
  expect(await parties.invite('stranger', anna.player)).toBe('already');
  expect(parties.join('anna', anna.inviteId())).toBe('joined');
  expect(await parties.invite('anna', anna.player)).toBe('already');
  // Not from another camp
  const cleo = await go('cleo', hidden);
  expect(await parties.invite('stranger', cleo.player)).toBe('gone');
});

test('strangers are kept out by those who only want friends, or have blocked them', async () => {
  const [anna, ben] = [await go('anna', everyones), await go('ben', everyones)];
  const stranger = await go('stranger', everyones);
  await friends.changePrivacy('ben', { partyInvites: 'friends' });
  expect(await parties.invite('stranger', ben.player)).toBe('closed');
  expect(await parties.invite('anna', ben.player)).toBe('invited');
  await friends.block('anna', stranger.player);
  expect(await parties.invite('stranger', anna.player)).toBe('closed');
  expect(anna.invites()).toEqual([]);
});

test('guests are in parties as anyone else, going by their browser', async () => {
  const anna = await go('anna', everyones);
  const inbox: ServerEvent[] = [];
  const guest = guestOf('browser') ?? '';
  const visit = (player: string, camp: Camp) => {
    const who = { player, account: null, browser: 'browser', address: null, name: 'guest', look: randomLook() };
    const entered = friends.enter({ ...who, camp, send: (event) => void inbox.push(event), remove: () => {} });
    parties.enter(guest);
    return entered;
  };
  await visit('guest', everyones);
  expect(await parties.invite('anna', 'guest')).toBe('invited');
  expect(parties.join(guest, anna.party()?.id ?? '')).toBe('joined');
  expect(anna.party()?.members.map(({ name }) => name)).toEqual(['anna', 'guest']);
  // At another camp they are still the same, and can invite others
  await friends.leave('guest');
  parties.leave(guest);
  await visit('guest again', everyones);
  await go('ben', everyones).then((ben) => parties.invite(guest, ben.player));
  expect(anna.party()?.waiting).toMatchObject([{ name: 'ben' }]);
  // Until someone doesn't want them there
  await friends.block('anna', 'guest again');
  expect(anna.party()).toBeNull();
  expect(inbox.findLast((event) => event.type === 'party')?.party).toBeNull();
});

test('those who come back after a restart can tell that it ended their party', async () => {
  const [anna] = await together('ben');
  expect(anna.runs().size).toBe(1);
  parties = new Parties(friends);
  const back = await go('anna', everyones);
  expect(back.party()).toBeNull();
  expect(back.runs()).not.toEqual(anna.runs());
});

test('a party can be there before anyone else is in it', async () => {
  const anna = await go('anna', everyones);
  expect(parties.create('anna')).toBe(true);
  expect(parties.create('anna')).toBe(false);
  expect(anna.party()).toMatchObject({ isPublic: false, members: [{ name: 'anna' }] });
  expect(parties.create('nobody')).toBe(false);
  // It stays when someone has come and gone, and ends with the last one
  await go('ben', everyones);
  await parties.invite('anna', 'ben');
  parties.join('ben', anna.party()?.id ?? '');
  parties.quit('ben');
  expect(anna.party()?.members).toHaveLength(1);
  parties.quit('anna');
  expect(anna.party()).toBeNull();
  expect(friends.isInParty('anna', 'anna')).toBe(false);
});

test('anyone can join a public party, until the leader changes that', async () => {
  const [anna, stranger] = [await go('anna', everyones), await go('stranger', everyones)];
  parties.create('anna');
  const id = anna.party()?.id ?? '';
  expect(parties.join('stranger', id)).toBe('gone');
  expect(parties.listFor('stranger')).toEqual([]);

  expect(parties.setPublic('stranger', true)).toBe(false);
  expect(parties.setPublic('anna', true)).toBe(true);
  expect(parties.listFor('stranger')).toMatchObject([{ id, name: 'anna', size: 1 }]);
  expect(parties.listFor('anna')).toEqual([]);
  expect(parties.join('stranger', id)).toBe('joined');
  expect(parties.join('stranger', id)).toBe('gone');
  expect(stranger.party()).toMatchObject({ isPublic: true });
  expect(anna.news()).toEqual(['public', 'joined']);

  // Whoever was taken out needs an invite
  parties.remove('anna', memberId(anna, 'stranger'));
  expect(parties.listFor('stranger')).toEqual([]);
  expect(parties.join('stranger', id)).toBe('gone');
  await parties.invite('anna', stranger.player);
  expect(parties.join('stranger', id)).toBe('joined');

  await go('ben', everyones);
  parties.setPublic('anna', false);
  expect(parties.join('ben', id)).toBe('gone');
});

test('someone joins the party of whoever they see', async () => {
  const [anna] = [await go('anna', everyones), await go('stranger', everyones), await go('ben', hidden)];
  expect(await parties.joinWith('stranger', anna.player)).toBe('gone');
  parties.create('anna');
  expect(await parties.joinWith('stranger', anna.player)).toBe('gone');
  parties.setPublic('anna', true);
  expect(await parties.joinWith('stranger', anna.player)).toBe('joined');
  // A friend at another camp
  expect(await parties.joinWith('ben', 'anna')).toBe('joined');
  expect(anna.party()?.members).toHaveLength(3);
});

test('nobody sees the public party of someone who has blocked them', async () => {
  await go('anna', everyones);
  const stranger = await go('stranger', everyones);
  parties.create('anna');
  parties.setPublic('anna', true);
  await friends.block('anna', stranger.player);
  expect(parties.listFor('stranger')).toEqual([]);
});

test('the leader ends the party for everyone', async () => {
  const [anna, ben, cleo] = [await go('anna', everyones), await go('ben', everyones), await go('cleo', everyones)];
  await parties.invite('anna', 'ben');
  parties.join('ben', anna.party()?.id ?? '');
  await parties.invite('anna', 'cleo');
  expect(parties.end('ben')).toBe(false);
  expect(parties.end('anna')).toBe(true);
  for (const one of [anna, ben]) expect([one.party(), one.news().at(-1)]).toEqual([null, 'ended']);
  expect(cleo.invites()).toEqual([]);
});

test('a party can begin in the menu, and goes along from there', async () => {
  const [anna, ben, cleo] = [await go('anna', null), await go('ben', null), await go('cleo', null)];
  expect(await parties.invite('anna', 'ben')).toBe('invited');
  expect(await parties.invite('anna', 'cleo')).toBe('invited');
  for (const [name, visit] of [['ben', ben] as const, ['cleo', cleo] as const])
    expect(parties.join(name, visit.inviteId())).toBe('joined');
  expect(ben.party()?.members).toMatchObject([
    { name: 'anna', isOnline: true, inMenu: true, camp: null, player: null },
    { name: 'ben', inMenu: true },
    { name: 'cleo', inMenu: true },
  ]);
  // There's nothing to hear there
  expect(voices).toEqual([]);
  // Nobody is anywhere yet
  parties.bring('anna');
  expect(ben.follows()).toEqual([]);

  parties.setComesAlong('cleo', false);
  const there = await go('anna', hidden, anna);
  expect(ben.follows()).toEqual(['BCDFGH']);
  expect(cleo.follows()).toEqual([]);
  expect(voices).toEqual([memberId(ben, 'anna')]);
  const benThere = await go('ben', hidden, ben);
  expect(benThere.party()?.members[0]).toMatchObject({ inMenu: false, player: there.player });
});

test('whoever leads takes everyone along again after having been in the menu', async () => {
  const [anna, ben] = await together('ben');
  const annaBack = await go('anna', null, anna);
  expect(names(annaBack)).toEqual(['anna', 'ben']);
  const benBack = await go('ben', null, ben);
  // They keep their place for as long as the menu is open
  clock.now += 1_000_000;
  parties.goOn();
  expect(names(benBack)).toEqual(['anna', 'ben']);
  await go('anna', everyones, annaBack);
  expect(benBack.follows()).toEqual([null]);
});

test('the menu in another window changes nothing about where someone is', async () => {
  const [anna, ben] = await together('ben');
  const menu = await go('anna', null);
  expect(ben.party()?.members[0]).toMatchObject({ inMenu: false, player: anna.player });
  // It still shows what's going on
  expect(names(menu)).toEqual(['anna', 'ben']);
  await quit('anna', anna);
  expect(ben.party()?.members[0]).toMatchObject({ isOnline: true, inMenu: true, player: null });
  await quit('anna', menu);
  expect(ben.party()?.members[0]).toMatchObject({ isOnline: false, inMenu: false });
});

test('those in the menu are not at the same place', async () => {
  const [anna, stranger] = [await go('anna', null), await go('stranger', null)];
  expect(await parties.invite('stranger', anna.player)).toBe('gone');
  expect(await friends.ask('stranger', anna.player)).toBe('gone');
  expect(await friends.block('anna', stranger.player)).toBe('gone');
  // A friend sees them, but can't write to them
  await go('ben', everyones);
  const { friends: seen } = await friends.of('ben');
  expect(seen.find(({ name }) => name === 'anna')).toMatchObject({ isOnline: true, inMenu: true, camp: null });
  expect(await friends.invite('anna', 'ben')).toBe(false);
});
