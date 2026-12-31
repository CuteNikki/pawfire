import {
  CLOSE_AGAIN,
  CLOSE_BANNED,
  CLOSE_BLOCKED,
  CLOSE_ELSEWHERE,
  CLOSE_FULL,
  CLOSE_GONE,
  CLOSE_GUEST,
  packMoves,
  parseClientEvent,
  refuseJoin,
  SEND_RATE,
  type ClientEvent,
  type ServerEvent,
} from '@pawfire/shared';

import { readDevelopers, setUpAccounts } from './accounts';
import type { Visitor } from './accounts/accounts';
import { addressOf, publicOnly } from './address';
import { BenchmarkStore } from './benchmarks/benchmark-store';
import { benchmarkRoutes } from './benchmarks/routes';
import type { Camp } from './camps/camp';
import { CampHistory } from './camps/camp-history';
import { CampStore } from './camps/camp-store';
import { Camps, type Ending } from './camps/camps';
import { IslandMaker } from './camps/island-maker';
import { campRoutes } from './camps/routes';
import { Team } from './camps/team';
import { WrongCodes } from './camps/wrong-codes';
import { openDatabase } from './database';
import { openFiles } from './files';
import { FriendStore } from './friends/friend-store';
import { Friends } from './friends/friends';
import { guestOf } from './friends/guests';
import { friendRoutes } from './friends/routes';
import { Doors } from './moderation/kept-out';
import { Moderation, type Person } from './moderation/moderation';
import { ModerationStore } from './moderation/moderation-store';
import { moderationRoutes } from './moderation/routes';
import { Parties } from './parties/parties';
import { partyRoutes } from './parties/routes';
import { Ping } from './ping';
import { joinRoutes } from './program/join';
import { Programs } from './program/programs';
import { RateLimit } from './rate-limit';
import { Recorder } from './recorder/recorder';
import { Seats } from './seats';
import { campRoom, partyRoom, setUpVoice } from './voice';
import { isAllowed, nameIn } from './words/names';
import { nameRoutes } from './words/routes';
import { Talk } from './words/talk';

interface SocketData {
  id: string;
  /** With which session they came, as `Sessions` tells them apart. Null without one, and once it's known that they aren't signed in with it. */
  session: string | null;
  /** Looks who it is, if they are signed in, and what they are by then. */
  whoIs: () => Promise<Visitor | null>;
  /** The answer to that from when they said why they are here, and null until then. */
  visitor: Promise<Visitor | null>;
  /** Whether that couldn't be found out, as the database was away. They play as a guest until it can. */
  isUnsure: boolean;
  /** Whether they have no account, as far as it's known. Not if it can't be told right now. */
  isGuest: boolean;
  /** The id that their browser made up for itself, once they have asked to join. */
  browser: string | null;
  /** Where they connect from, if that can be told. */
  address: string | null;
  /** The same if nobody else can seem to be there. Everyone at that home shares the places for guests at a camp. */
  home: string | null;
  /** Has them hear those at their camp, and talk to them, once it's clear how. */
  giveVoice: (() => void) | null;
  /** How they were there when they last got a pass for that. */
  passedAs: ReturnType<typeof presenceOf> | null;
  /** Once they have asked to join, and where they then are. */
  joining: boolean;
  camp: Camp | null;
  /** How good their connection is, once they are at a camp. */
  ping: Ping | null;
  /** For those in the menu: how often they can change who they are, and whether they have been let in there. */
  menu: RateLimit | null;
  waits: boolean;
  /** How much they can send, of anything and of what has words in it. */
  messages: RateLimit;
  words: RateLimit;
  /** What they wrote last. */
  talk: Talk;
  /** How much of what they sent waits until it's clear who they are. */
  unsettled: number;
  /** When they were told what was done about them, or -Infinity. */
  toldAt: number;
  /** Nobody listens to them anymore, and they hear nothing, even if the connection isn't closed yet. */
  isGone: boolean;
}
type Socket = Bun.ServerWebSocket<SocketData>;

/** How often someone in the menu can change who they are, and in how many ms. */
const MENU_CHANGES = [10, 5000] as const;

/**
 * How many messages can come from one connection, and in how many ms it gets as many again. Any more aren't even read. A game sends about
 * 15 in a second, and 23 in its busiest one. When its line was stuck for half a minute, all of them come at once.
 */
const MESSAGES = [1500, 15_000] as const;
/** The same for what is looked through for hateful words, which takes much longer than anything else. A camp takes a line a second. */
const WORDS = [40, 10_000] as const;
const HAS_WORDS: readonly ClientEvent['type'][] = ['chat', 'party-chat', 'friend-chat', 'announce', 'details'];

/** What pings of our own say, as Bun sends others by itself. */
const PING = 'ping';
/** How often it looks how good the connections are, in ms. */
const PING_EVERY = 3000;
/** How often it looks which sessions are over that someone is connected with, in ms. Less in a test. */
const SESSIONS_EVERY = Number(Bun.env.SESSIONS_EVERY ?? 10 * 60_000);
/** How often it asks again who someone is, if the database was away, in ms. Less in a test. */
const UNSURE_EVERY = Number(Bun.env.UNSURE_EVERY ?? 10_000);

/** How much waits at once until it's clear who sent it. Nobody writes more in that moment, and it would all stay in memory. */
const MOST_UNSETTLED = 5;

/** How long someone has to read why they are sent out, in ms. The game loses what comes right before the end of its connection. */
const READS = 1000;

/** What someone hears in the chat about a word that isn't allowed. Older games don't show it in the menu that they open with. */
const NOT_SENT = "That message wasn't sent, as it has a word that isn't allowed here.";
const NOT_NAMED = "Your name has a word that isn't allowed here, so the others see you as Someone. Pick another one.";
const CAMP_NOT_NAMED = "The camp can't be called that, as it has a word that isn't allowed here.";

/**
 * How many guests can be at one camp from the same network, such as at a school. More of them would only have to sign in, and nobody can
 * take everyone's place with nothing but connections.
 */
const MOST_GUESTS = 20;
/** Why someone can't join right now, after "You can't play until ... Reason:", and in how many ms to try again. */
const TOO_MANY_CODES = "too many wrong camp codes from your network. Everyone's camp is open.";
const TOO_MANY_GUESTS = 'too many guests from your network are at this camp. Sign in, or pick another one.';
const TRY_AGAIN = 60_000;

/** What it's called when a connection ends without anyone having closed it. */
const CLOSE_LOST = 1006;
/** Those of our own after which a game comes back to the same camp right away. */
const COMES_BACK = [CLOSE_ELSEWHERE, CLOSE_AGAIN];
/** Close code for something that went wrong here, and may work again later. */
const CLOSE_ERROR = 1011;

/** How many reverse proxies are in front of this server. */
const PROXIES = Number(Bun.env.PROXIES ?? 0);

const database = Bun.env.DATABASE_URL ? openDatabase(Bun.env.DATABASE_URL) : null;
const { routes, visitors } = setUpAccounts(
  Bun.env,
  database,
  forgetAccount,
  (ids) => moderation?.connect(ids),
  comeAgain,
  (session) => endLines([session]),
);
const friends = database && visitors && new Friends(new FriendStore(database));
const moderation =
  database && visitors && new Moderation(new ModerationStore(database), readDevelopers(Bun.env.DEVELOPERS));
const campStore = database && new CampStore(database);
const maker = new IslandMaker();
const camps = new Camps(campStore, visitors !== null, undefined, (seed) => maker.make(seed));
const team = database && campStore && moderation && new Team(camps, campStore, new CampHistory(database), moderation);
const doors = database && moderation && team && new Doors(database, moderation, team);

/** Where each account plays, which is only one place at a time. */
const seats = new Seats();

const voice = setUpVoice(Bun.env);
/** The built game, where nothing else hands it out. */
const files = Bun.env.GAME_FILES ? await openFiles(Bun.env.GAME_FILES) : null;

const parties =
  friends &&
  new Parties(friends, (party, member, account, send) => {
    void voice
      ?.passFor(member, partyRoom(party), {
        listensOnly: account === null,
        mayTalk: account === null || moderation?.mayAccountTalk(account),
      })
      .then((pass) => send({ type: 'party-voice', party, member, ...pass }));
  });
if (friends && team) {
  // Whoever is blocked doesn't help with a camp anymore, and shares no party
  const { onBlocked } = friends;
  friends.onBlocked = (account, other) => {
    onBlocked(account, other);
    team.forget(account, other).catch((error: unknown) => console.error('Doing without someone:', error));
  };
}
if (doors)
  doors.onSentOut = (account, camp) => {
    friends?.sentOut(account, camp);
    parties?.sentOut(account, camp);
  };
if (team)
  team.onRecoded = (camp) => {
    friends?.tellAgain(camp).catch(cantTell);
    parties?.tellAgain();
  };
/** Whoever plays with this account comes back as who they are by now, and can do nothing until then. */
function comeAgain(account: string) {
  for (const { close } of moderation?.playing(account) ?? []) close(CLOSE_AGAIN, 'Their account has changed');
}
/** Every connection there is, also of those who haven't said yet why they are here. */
const lines = new Set<Socket>();
/**
 * Whoever came with these sessions isn't that account anymore, wherever they are: somebody else may sit there by now. They come back as a
 * guest, as after losing the connection. The same account on another device stays what it is.
 */
function endLines(sessions: readonly string[]) {
  for (const socket of lines)
    if (socket.data.session !== null && sessions.includes(socket.data.session))
      sendAway(socket, CLOSE_AGAIN, 'They signed out');
}
/** Sessions also run out by themselves, or end at another server. Whoever is about to join is asked for theirs then. */
async function endOldLines() {
  const sessions = new Set(
    [...lines]
      .filter(({ data }) => data.joining)
      .map(({ data }) => data.session)
      .filter((session) => session !== null),
  );
  if (sessions.size) endLines((await visitors?.ended([...sessions])) ?? []);
}
/**
 * Whoever came while the database was away may have an account, and with it a ban. Then they come back as who they are, but not before it's
 * there again: their game would only try over and over.
 */
async function askAgain() {
  for (const socket of lines) {
    if (!socket.data.isUnsure || socket.data.isGone) continue;
    const visitor = await socket.data.whoIs();
    if (socket.data.isUnsure) return;
    if (visitor) sendAway(socket, CLOSE_AGAIN, 'It is clear now who they are');
  }
}
/** An account is gone, and whoever plays with it is a guest. */
function forgetAccount(account: string) {
  team?.forgetAccount(account);
  moderation?.forget(account);
  comeAgain(account);
}

const programs = new Programs();
const wrongCodes = new WrongCodes();

/** Everyone at a camp, by their ids. */
const sockets = new Map<string, Socket>();
if (friends && moderation) friends.isStaff = (account) => moderation.isStaff(account);
if (moderation) {
  moderation.onVoice = (account) => parties?.renew(account);
  moderation.onUnseen = (player) => vanish(sockets.get(player)?.data);
}

if (moderation && voice) {
  const recorder = new Recorder(Bun.env, ({ report, sound }) => {
    if (sound) moderation.keepSound(report, sound).catch((error: unknown) => console.error('Keeping a sound:', error));
  });
  const partyNameOf = ({ visitor, browser }: Person) => visitor?.id ?? guestOf(browser);
  moderation.onVoiceReport = (report, about, from) => {
    const [them, me] = [partyNameOf(about), partyNameOf(from)];
    // Only what whoever reported them could hear as well
    const shared = them && me ? parties?.sharedWith(them, me) : null;
    recorder.keep(report, [
      { room: campRoom(about.camp.id), identity: about.player },
      ...(shared ? [{ room: partyRoom(shared.party), identity: shared.member }] : []),
    ]);
  };
}

camps.onVoice = (camp) => {
  for (const { data } of sockets.values()) if (data.camp === camp) data.giveVoice?.();
};

const cantTell = (error: unknown) => console.error('Telling friends:', error);

/** Their account, or what they go by as a guest. */
const whoIs = async ({ visitor, browser }: SocketData) => (await visitor)?.id ?? guestOf(browser);

/** What was sent last, as most of it goes to everyone at a camp. */
let last: { event: ServerEvent; text: string } | null = null;
function textOf(event: ServerEvent) {
  if (last?.event !== event) last = { event, text: JSON.stringify(event) };
  return last.text;
}

function tell(socket: Socket, event: ServerEvent) {
  if (socket.data.isGone) return;
  if (event.type === 'measure') socket.data.toldAt = performance.now();
  socket.send(event.type === 'moves' ? packMoves(event) : textOf(event));
}

const isHere = ({ readyState, data }: Socket) => readyState === WebSocket.OPEN && !data.isGone;

/**
 * Everything goes on without them. `isLost` is for whoever lost the connection and may be back in a moment, also if it looks as if they
 * left. `ending` says whether the camp still opens for them with the code it had when they came.
 */
function forget(data: SocketData, isLost: boolean, ending: Ending) {
  if (data.isGone) return;
  data.isGone = true;
  // First, as the camp still knows whether anyone saw them there
  friends?.leave(data.id).catch(cantTell);
  moderation?.leave(data.id);
  data.camp?.leave(data.id, isLost);
  if (data.camp) camps.left(data.camp, data.browser, data.id, ending);
  sockets.delete(data.id);
  programs.close(data.id);
  void data.visitor.then((visitor) => visitor && seats.leave(visitor.id, data.id));
  void whoIs(data).then((who) => who && parties?.leave(who));
}

/** Sends someone away for good. They are gone at once, but only hear of it when they had the time to read why. */
function sendAway(socket: Socket, code: number, reason: string) {
  if (socket.data.isGone) return;
  // Such as the line that broke, once they are here on another one
  forget(socket.data, code === CLOSE_ELSEWHERE, COMES_BACK.includes(code) ? 'lost' : 'sent-out');
  const wait = socket.data.toldAt + READS - performance.now();
  if (wait > 0) setTimeout(() => socket.close(code, reason), wait);
  else socket.close(code, reason);
}

/** Doesn't let someone in for now. What a ban says is all that every game shows, whatever the reason is. */
function turnAway(socket: Socket, note: string) {
  tell(socket, {
    type: 'measure',
    measure: 'game',
    reason: 'other',
    note,
    until: Date.now() + TRY_AGAIN,
    lifted: false,
  });
  sendAway(socket, CLOSE_BANNED, 'Not right now');
}

/** Whether as many guests as can be there are at a camp from the same home. */
function isCrowded(camp: Camp, home: string | null) {
  if (home === null) return false;
  const guests = sockets.values().filter(({ data }) => data.camp === camp && data.home === home && data.isGuest);
  return guests.reduce((sum) => sum + 1, 0) >= MOST_GUESTS;
}

/** Whether someone was at a camp a moment ago and comes back, by the id they had there. */
const comesBack = (was: string | undefined, camp: Camp) =>
  was !== undefined && (sockets.get(was)?.data.camp === camp || moderation?.hasLeft(was, camp) === true);

/** Does something once it's clear who they are. What's too much until then is left out, and nobody is told. */
function whenSettled(data: SocketData, act: (visitor: Visitor | null) => unknown) {
  if (data.unsettled >= MOST_UNSETTLED) return;
  data.unsettled++;
  void data.visitor.then((visitor) => {
    data.unsettled--;
    act(visitor);
  });
}

async function join(socket: Socket, event: Extract<ClientEvent, { type: 'join' }>) {
  const { camp: code } = event;
  const found = await camps.find(code);
  // It may have another one since they came
  const again = found || code === null ? null : await camps.findAgain(code, event.browser, event.was);
  const camp = found ?? again;
  const { id, address } = socket.data;
  if (code !== null && wrongCodes.isOver(address) && !again && !(camp && comesBack(event.was, camp))) {
    turnAway(socket, TOO_MANY_CODES);
    return;
  }
  if (!camp) {
    if (code !== null) wrongCodes.add(address, code);
    sendAway(socket, CLOSE_GONE, 'There is no such camp');
    return;
  }
  const { look, browser, was } = event;
  const name = nameIn(event.name);
  const guest: Person = { player: id, visitor: null, name, look, browser, address };
  // Nobody owns everyone's camp, so nearly nobody has to wait there either
  const waits = event.camp !== null || camp.about.accountsOnly || event.hidden || moderation?.isInDoubt(guest);
  const known: Person = { ...guest, visitor: waits ? await socket.data.visitor : null };
  const account = known.visitor?.id ?? null;
  const role = known.visitor?.role ?? null;
  const send = (out: ServerEvent) => {
    // What they write comes back to them when it gets to anyone
    if (out.type === 'chat' && out.id === id) moderation?.hear(id, out.text, out.to ?? null);
    tell(socket, out);
  };
  if (moderation?.letsIn(known, send) === false) {
    sendAway(socket, CLOSE_BANNED, 'They are banned');
    return;
  }
  if (camp.about.accountsOnly && account === null) {
    sendAway(socket, CLOSE_GUEST, 'This camp is only for players with an account');
    return;
  }
  const who = { player: id, name, look, browser, address };
  // Those who look after the game get in everywhere
  if (!role && ((await friends?.isUnwanted({ ...who, account }, camp)) || (await doors?.isShut(camp, known)))) {
    sendAway(socket, CLOSE_BLOCKED, 'The owner does not want them there');
    return;
  }
  await camps.ready(camp);
  // For guests it's too much then, but not for anyone else
  if (isCrowded(camp, socket.data.home)) await socket.data.visitor;
  // They may have left while this took its time
  if (!isHere(socket)) return;
  // Whoever lost the connection may be back before that one is closed, and isn't there twice
  const lost = was === undefined ? undefined : sockets.get(was);
  if (lost && browser !== null && lost.data.browser === browser) sendAway(lost, CLOSE_ELSEWHERE, 'They came back');
  if (!role && !camp.hasRoomFor(account)) {
    sendAway(socket, CLOSE_FULL, 'The camp is full');
    return;
  }
  if (socket.data.isGuest && isCrowded(camp, socket.data.home)) {
    turnAway(socket, TOO_MANY_GUESTS);
    return;
  }
  const close = (code: number, reason: string) => sendAway(socket, code, reason);
  const sit = (visitor: string) => {
    const isFree = seats.take(visitor, { id, close: () => close(CLOSE_ELSEWHERE, 'They play somewhere else') }, was);
    if (!isFree) close(CLOSE_ELSEWHERE, 'They play somewhere else already');
    return isFree;
  };
  if (account !== null && !sit(account)) return;
  socket.data.camp = camp;
  sockets.set(id, socket);
  socket.data.ping = new Ping(() => void socket.ping(PING));
  camp.join(id, { ...event, name }, send, account, role, socket.data.ping);
  if (name !== event.name) send({ type: 'announcement', text: NOT_NAMED, failed: true });
  socket.data.ping.measure();
  // They can already play while they get this
  void socket.data.visitor.then((visitor) => {
    if (!isHere(socket)) return;
    // Where nobody had to wait for it, it's only clear now who they are
    if (visitor && account === null && !sit(visitor.id)) return;
    const person: Person = { ...guest, visitor };
    if (visitor && event.program) programs.open({ id, account: visitor.id, address, send });
    moderation?.enter({ ...person, camp, send, close });
    // It may have been their last visit
    if (!isHere(socket)) return;
    moderation?.arrive(id);
    // Without an account, someone who bothers others would just be the next guest. Where nobody has one, everyone can talk.
    const listensOnly = visitors !== null && visitor === null;
    const giveVoice = () => {
      const presence = presenceOf(id, camp);
      socket.data.passedAs = presence;
      // Their game leaves by itself when the owner turns it off
      if (!camp.about.voice) return;
      const allowed = {
        listensOnly,
        mayTalk: moderation?.mayTalk(person),
        unseen: presence === 'listening',
        hidden: presence !== 'seen',
      };
      void voice?.passFor(id, campRoom(camp.id), allowed).then((pass) => {
        if (isHere(socket) && camp.about.voice) send({ type: 'voice', ...pass });
      });
    };
    giveVoice();
    socket.data.giveVoice = giveVoice;
    const remove = () => {
      if (!moderation?.roleOf(id)) close(CLOSE_BLOCKED, 'The owner does not want them there');
    };
    const isHidden = () => camp.isHidden(id);
    const isStaff = () => Boolean(moderation?.roleOf(id));
    friends?.enter({ ...who, account: visitor?.id ?? null, camp, send, remove, isHidden, isStaff }).catch(cantTell);
    const partyOf = visitor?.id ?? guestOf(browser);
    if (partyOf) parties?.enter(partyOf);
  });
}

/** Whether the others at a camp see someone, and if not, whether that's to listen to them for a report. */
const presenceOf = (id: string, camp: Camp) =>
  moderation?.listens(id) ? 'listening' : camp.isHidden(id) ? 'hidden' : 'seen';

/** Someone may be hidden from now on, or not anymore. Otherwise the voice server would tell the others that they are still there. */
function vanish(data: SocketData | undefined) {
  if (!data?.camp) return;
  friends?.vanish(data.id).catch(cantTell);
  if (presenceOf(data.id, data.camp) !== data.passedAs) data.giveVoice?.();
}

/** Someone is in the menu, where they have their friends and their party, but no camp. */
async function wait(socket: Socket, { name: called, look, program }: Extract<ClientEvent, { type: 'menu' }>) {
  const name = nameIn(called);
  const { id: player, address, browser } = socket.data;
  const visitor = await socket.data.visitor;
  const send = (out: ServerEvent) => tell(socket, out);
  const who = { player, name, look, browser, address };
  if (moderation?.letsIn({ ...who, visitor }, send) === false) {
    sendAway(socket, CLOSE_BANNED, 'They are banned');
    return;
  }
  // They may have left while this took its time
  if (!isHere(socket)) return;
  moderation?.wait({ ...who, visitor, send, close: (code, reason) => sendAway(socket, code, reason) });
  socket.data.waits = true;
  if (visitor && program) programs.open({ id: player, account: visitor.id, address, send });
  friends
    ?.enter({
      ...who,
      account: visitor?.id ?? null,
      camp: null,
      send,
      remove: () => {},
      isStaff: () => Boolean(visitor?.role),
    })
    .catch(cantTell);
  const partyOf = visitor?.id ?? guestOf(browser);
  if (partyOf) parties?.wait(partyOf);
}

/** With whom someone does something, which can't be if one of them has blocked the other. */
function whomFor(event: ClientEvent, camp: Camp | null) {
  switch (event.type) {
    case 'touch':
    case 'offer':
    case 'splat':
      return event.to;
    case 'accept':
      return event.from;
    case 'sit-down':
      return camp?.across(event) ?? null;
    default:
      return null;
  }
}

type Words = Extract<ClientEvent, { type: 'chat' | 'party-chat' | 'friend-chat' | 'announce' }>;

/** Whether nobody gets what someone writes, as it has a hateful word. They hear why, and can't write for a while if it's one for sure. */
function isHateful(socket: Socket, event: Words) {
  const { data } = socket;
  const to = `${event.type} ${'to' in event ? (event.to ?? '') : ''}`;
  const found = data.talk.find(event.text, to, performance.now());
  if (!found) return false;
  // In the menu, games up to build 2518 don't show an announcement, but they do show what someone writes to the party
  if (data.waits) tell(socket, { type: 'party-chat', id: '', name: 'Pawfire', text: NOT_SENT });
  else tell(socket, { type: 'announcement', text: NOT_SENT, failed: true });
  if (found === 'clear') moderation?.silence(data.id, event.text);
  return true;
}

/** Someone writes to a friend or their party, which works from anywhere. */
function write(data: SocketData, event: Extract<ClientEvent, { type: 'friend-chat' | 'party-chat' }>) {
  const { text } = event;
  if (event.type === 'party-chat') {
    void whoIs(data).then((who) => who && parties?.say(who, text, data.id));
    return;
  }
  void friends
    ?.write(data.id, event.to, text)
    .then((player) => player && moderation?.hear(data.id, text, player))
    .catch(cantTell);
}

const server = Bun.serve<SocketData>({
  hostname: Bun.env.HOST ?? 'localhost',
  port: Number(Bun.env.PORT ?? 3002),
  routes: {
    ...routes,
    ...campRoutes(camps, visitors, PROXIES, wrongCodes),
    ...nameRoutes(PROXIES),
    ...joinRoutes(camps, programs, visitors, PROXIES, wrongCodes),
    ...(friends && visitors && friendRoutes(friends, visitors)),
    ...(parties && visitors && partyRoutes(parties, visitors)),
    ...(moderation && doors && team && visitors && moderationRoutes(moderation, doors, team, visitors)),
    ...(database && visitors && benchmarkRoutes(new BenchmarkStore(database), visitors, PROXIES)),
  },
  // Nobody sends more than their characters
  maxRequestBodySize: 65_536,
  fetch(request, self) {
    const { pathname } = new URL(request.url);
    if (pathname === '/health') return Response.json({ status: 'ok' });
    if (pathname === '/status') return Response.json({ players: camps.players });
    if (pathname === '/ws') {
      // Another website that someone has open can't act as them
      const isFromHere = visitors && request.headers.get('Origin') === visitors.origin;
      const whoIs = async () => {
        const visitor = isFromHere ? await visitors.visitorOf(request).catch(() => undefined) : null;
        data.isUnsure = visitor === undefined;
        data.isGuest = visitor === null;
        if (visitor === undefined) return null;
        // The program sends what it began with whenever it comes back, also when that's over. Then they are a guest, who can stay.
        if (!visitor) data.session = null;
        return visitor;
      };
      const from = [request, self.requestIP(request)?.address, PROXIES] as const;
      const data: SocketData = {
        id: crypto.randomUUID(),
        session: isFromHere ? visitors.sessionOf(request) : null,
        whoIs,
        visitor: Promise.resolve(null),
        isUnsure: false,
        isGuest: true,
        browser: null,
        address: addressOf(...from),
        home: publicOnly(addressOf(...from)),
        joining: false,
        camp: null,
        ping: null,
        giveVoice: null,
        passedAs: null,
        menu: null,
        waits: false,
        messages: new RateLimit(...MESSAGES, performance.now()),
        words: new RateLimit(...WORDS, performance.now()),
        talk: new Talk(),
        unsettled: 0,
        toldAt: -Infinity,
        isGone: false,
      };
      if (self.upgrade(request, { data })) return;
    }
    return files?.(request, self) ?? new Response('Not found', { status: 404 });
  },
  websocket: {
    // Bun pings by itself. A browser that stops answering is gone after this many seconds.
    idleTimeout: 30,
    maxPayloadLength: 4096,
    open(socket) {
      lines.add(socket);
    },
    message(socket, message) {
      if (socket.data.isGone || !socket.data.messages.take(performance.now())) return;
      const event = parseClientEvent(String(message));
      if (!event) {
        const code = socket.data.joining ? null : refuseJoin(String(message));
        if (code !== null) sendAway(socket, code, 'Nobody can join like that');
        return;
      }
      if (event.type === 'ping') {
        const pong: ServerEvent = { type: 'pong' };
        socket.send(JSON.stringify(pong));
        return;
      }
      const { data } = socket;
      if (HAS_WORDS.includes(event.type) && !data.words.take(performance.now())) return;
      const failed = (error: unknown) => {
        console.error('Letting someone in:', error);
        sendAway(socket, CLOSE_ERROR, 'Try again later');
      };
      if (event.type === 'menu' && !data.joining) {
        data.joining = true;
        data.browser = event.browser;
        data.visitor = data.whoIs();
        data.menu = new RateLimit(...MENU_CHANGES, performance.now());
      }
      if (event.type === 'menu' || data.menu) {
        if (event.type === 'menu') {
          if (data.menu?.take(performance.now())) wait(socket, event).catch(failed);
          return;
        }
        // Everything else is only for those at a camp
        const isLetter = event.type === 'friend-chat' || event.type === 'party-chat';
        if (isLetter && data.waits && moderation?.mayWrite(data.id) !== false && !isHateful(socket, event))
          write(data, event);
        return;
      }
      if (event.type !== 'join') {
        if (event.type === 'ghost' || event.type === 'go-to' || event.type === 'bring' || event.type === 'announce') {
          if (event.type === 'announce' && isHateful(socket, event)) return;
          moderation?.handle(data.id, event);
          if (event.type === 'ghost') vanish(data);
          return;
        }
        const { camp } = data;
        if (event.type === 'details' && camp) {
          if ((event.changed?.includes('name') ?? true) && !isAllowed(event.details.name)) {
            tell(socket, { type: 'announcement', text: CAMP_NOT_NAMED, failed: true });
            return;
          }
          whenSettled(data, (visitor) => void camps.changeFrom(camp, data.id, visitor?.id ?? null, event));
          return;
        }
        if (event.type === 'look-into') {
          void moderation
            ?.lookInto(data.id, event.report)
            .then((worked) => worked && vanish(data))
            .catch(cantTell);
          return;
        }
        const writes = event.type === 'chat' || event.type === 'party-chat' || event.type === 'friend-chat';
        // It's a line in everyone's chat as well, only without any words of their own
        const rolls = event.type === 'roll';
        const act = () => {
          if (rolls && moderation?.mayWrite(data.id) === false) {
            moderation.tellSilenced(data.id);
            return;
          }
          // They know, as the game tells them when they try
          if (writes && moderation?.mayWrite(data.id) === false) return;
          if (writes && isHateful(socket, event)) return;
          // What a party writes isn't kept for reports
          if (writes && event.type !== 'party-chat' && moderation?.hasRoomFor(data.id) === false) {
            moderation.tellFull(data.id);
            return;
          }
          if (event.type === 'friend-chat' || event.type === 'party-chat') {
            write(data, event);
            return;
          }
          const whom = whomFor(event, data.camp);
          if (whom !== null && friends?.areApart(data.id, whom)) {
            // Nobody is told that it did nothing. A seat just looks taken.
            if (event.type === 'sit-down') data.camp?.showTable(data.id, event.table);
            return;
          }
          const whispersTo = event.type === 'chat' ? event.to : undefined;
          // Whoever comes back has another id. Those that nobody sees must sound just like those who left. Older games don't know this
          // one, and would send the next line to everyone after `whisper-closed`.
          if (whispersTo !== undefined && !data.camp?.reaches(data.id, whispersTo)) {
            tell(socket, { type: 'whisper-gone', to: whispersTo });
            return;
          }
          if (whispersTo !== undefined && friends?.hears(whispersTo, data.id) === false) {
            tell(socket, { type: 'whisper-closed', to: whispersTo });
            return;
          }
          const typesTo = event.type === 'typing' && event.on && (event.to ?? null);
          if (typesTo !== false) {
            if (moderation?.mayWrite(data.id) === false || moderation?.isHere(data.id) === false) return;
            if (typesTo !== null && friends?.hears(typesTo, data.id) === false) return;
          }
          data.camp?.handle(data.id, event);
        };
        // Before it's clear who they are, nobody knows whether they may write. They are let in first once it is.
        if ((writes || rolls) && moderation?.isHere(data.id) === false)
          whenSettled(data, () => !data.isGone && moderation.isHere(data.id) && act());
        else act();
        return;
      }
      if (data.joining) return;
      data.joining = true;
      data.browser = event.browser;
      // Not any sooner, as nobody could tell them about what changes until now
      data.visitor = data.whoIs();
      join(socket, event).catch(failed);
    },
    pong({ data }, message) {
      if (String(message) === PING) data.ping?.answered();
    },
    close(socket, code) {
      lines.delete(socket);
      forget(socket.data, true, code === CLOSE_LOST ? 'lost' : 'closed');
    },
  },
});

setInterval(() => camps.move(), 1000 / SEND_RATE);
setInterval(() => camps.tellPings(), PING_EVERY);
setInterval(() => {
  endOldLines().catch((error: unknown) => console.error('Looking for sessions that are over:', error));
}, SESSIONS_EVERY);
setInterval(() => {
  askAgain().catch((error: unknown) => console.error('Asking again who someone is:', error));
}, UNSURE_EVERY);
camps.goOn();
moderation?.goOn();
setInterval(() => {
  camps.goOn();
  moderation?.goOn();
  team?.goOn();
  friends?.goOn();
  parties?.goOn();
}, 1000);

console.log(`Game server on ${server.url}`);
