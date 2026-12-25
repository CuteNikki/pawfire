import {
  CLOSE_BLOCKED,
  CLOSE_FULL,
  CLOSE_GONE,
  CLOSE_GUEST,
  packMoves,
  parseClientEvent,
  SEND_RATE,
  type ClientEvent,
  type ServerEvent,
} from '@campfire/shared';

import { setUpAccounts } from './accounts';
import { addressOf } from './address';
import type { Camp } from './camps/camp';
import { CampStore } from './camps/camp-store';
import { Camps } from './camps/camps';
import { campRoutes } from './camps/routes';
import { openDatabase } from './database';
import { openFiles } from './files';
import { FriendStore } from './friends/friend-store';
import { Friends } from './friends/friends';
import { guestOf } from './friends/guests';
import { friendRoutes } from './friends/routes';
import { Parties } from './parties/parties';
import { partyRoutes } from './parties/routes';
import { setUpVoice } from './voice';

interface SocketData {
  id: string;
  /** Who it is, if they are signed in. */
  account: Promise<string | null>;
  /** The id that their browser made up for itself, once they have asked to join. */
  browser: string | null;
  /** Where they connect from, if that can be told. */
  address: string | null;
  /** Once they have asked to join, and where they then are. */
  joining: boolean;
  camp: Camp | null;
}
type Socket = Bun.ServerWebSocket<SocketData>;

/** Close code for something that went wrong here, and may work again later. */
const CLOSE_ERROR = 1011;

/** How many reverse proxies are in front of this server. */
const PROXIES = Number(Bun.env.PROXIES ?? 0);

const database = Bun.env.DATABASE_URL ? openDatabase(Bun.env.DATABASE_URL) : null;
const { routes, visitors } = setUpAccounts(Bun.env, database);
const friends = database && visitors && new Friends(new FriendStore(database));
const camps = new Camps(database && new CampStore(database), visitors !== null);

const voice = setUpVoice(Bun.env);
/** The built game, where nothing else hands it out. */
const files = Bun.env.GAME_FILES ? await openFiles(Bun.env.GAME_FILES) : null;

const parties =
  friends &&
  new Parties(friends, (party, member, send) => {
    void voice?.passFor(member, `party-${party}`).then((pass) => send({ type: 'party-voice', party, ...pass }));
  });

const cantTell = (error: unknown) => console.error('Telling friends:', error);

/** Their account, or what they go by as a guest. */
const whoIs = async ({ account, browser }: SocketData) => (await account) ?? guestOf(browser);

/** What was sent last, as most of it goes to everyone at a camp. */
let last: { event: ServerEvent; text: string } | null = null;
function textOf(event: ServerEvent) {
  if (last?.event !== event) last = { event, text: JSON.stringify(event) };
  return last.text;
}

async function join(socket: Socket, event: Extract<ClientEvent, { type: 'join' }>) {
  const camp = await camps.find(event.camp);
  if (!camp) {
    socket.close(CLOSE_GONE, 'There is no such camp');
    return;
  }
  // Nobody owns everyone's camp, so nobody has to wait there either
  const account = event.camp === null ? null : await socket.data.account;
  if (camp.about.accountsOnly && account === null) {
    socket.close(CLOSE_GUEST, 'This camp is only for players with an account');
    return;
  }
  const { id, address } = socket.data;
  const { name, look, browser } = event;
  const who = { player: id, name, look, browser, address };
  if (await friends?.isUnwanted({ ...who, account }, camp)) {
    socket.close(CLOSE_BLOCKED, 'The owner does not want them there');
    return;
  }
  // They may have left while this took its time
  if (socket.readyState !== WebSocket.OPEN) return;
  if (!camp.hasRoomFor(account)) {
    socket.close(CLOSE_FULL, 'The camp is full');
    return;
  }
  socket.data.camp = camp;
  const send = (out: ServerEvent) => void socket.send(out.type === 'moves' ? packMoves(out) : textOf(out));
  camp.join(id, event, send, account);
  const remove = () => socket.close(CLOSE_BLOCKED, 'The owner does not want them there');
  // They can already play while they get this
  void socket.data.account.then((visitor) => {
    if (socket.readyState !== WebSocket.OPEN) return;
    // Without an account, someone who bothers others would just be the next guest. Where nobody has one, it's for everyone.
    if (voice && visitors && visitor === null) send({ type: 'voice-closed' });
    else
      void voice?.passFor(id, event.camp ?? 'everyone').then((pass) => {
        if (socket.readyState === WebSocket.OPEN) send({ type: 'voice', ...pass });
      });
    friends?.enter({ ...who, account: visitor, camp, send, remove }).catch(cantTell);
    const partyOf = visitor ?? guestOf(browser);
    if (partyOf) parties?.enter(partyOf);
  });
}

const server = Bun.serve<SocketData>({
  hostname: Bun.env.HOST ?? 'localhost',
  port: Number(Bun.env.PORT ?? 3002),
  routes: {
    ...routes,
    ...campRoutes(camps, visitors),
    ...(friends && visitors && friendRoutes(friends, visitors)),
    ...(parties && visitors && partyRoutes(parties, visitors)),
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
      const account = isFromHere ? visitors.accountOf(request).catch(() => null) : Promise.resolve(null);
      const address = addressOf(request, self.requestIP(request)?.address, PROXIES);
      const data = { id: crypto.randomUUID(), account, browser: null, address, joining: false, camp: null };
      if (self.upgrade(request, { data })) return;
    }
    return files?.(request) ?? new Response('Not found', { status: 404 });
  },
  websocket: {
    // Bun pings by itself. A browser that stops answering is gone after this many seconds.
    idleTimeout: 30,
    maxPayloadLength: 4096,
    message(socket, message) {
      const event = parseClientEvent(String(message));
      if (!event) return;
      const { data } = socket;
      if (event.type !== 'join') {
        if (event.type === 'party-chat') {
          void whoIs(data).then((who) => who && parties?.say(who, event.text));
          return;
        }
        // Nobody is told that it did nothing
        if ((event.type === 'touch' || event.type === 'offer') && friends?.areApart(data.id, event.to)) return;
        if (event.type === 'chat' && event.to !== undefined && friends?.hears(event.to, data.id) === false) {
          const closed: ServerEvent = { type: 'whisper-closed', to: event.to };
          socket.send(JSON.stringify(closed));
          return;
        }
        data.camp?.handle(data.id, event);
        return;
      }
      if (data.joining) return;
      data.joining = true;
      data.browser = event.browser;
      join(socket, event).catch((error: unknown) => {
        console.error('Joining a camp:', error);
        socket.close(CLOSE_ERROR, 'Try again later');
      });
    },
    close({ data }) {
      data.camp?.leave(data.id);
      friends?.leave(data.id).catch(cantTell);
      void whoIs(data).then((who) => who && parties?.leave(who));
    },
  },
});

setInterval(() => camps.move(), 1000 / SEND_RATE);
camps.goOn();
setInterval(() => {
  camps.goOn();
  parties?.goOn();
}, 1000);

console.log(`Game server on ${server.url}`);
