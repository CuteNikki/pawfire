import { CLOSE_FULL, CLOSE_GONE, parseClientEvent, SEND_RATE, type ClientEvent } from '@campfire/shared';

import { setUpAccounts } from './accounts';
import type { Camp } from './camps/camp';
import { CampStore } from './camps/camp-store';
import { Camps } from './camps/camps';
import { campRoutes } from './camps/routes';
import { openDatabase } from './database';

interface SocketData {
  id: string;
  /** Who it is, if they are signed in. */
  account: Promise<string | null>;
  /** Once they have asked to join, and where they then are. */
  joining: boolean;
  camp: Camp | null;
}
type Socket = Bun.ServerWebSocket<SocketData>;

/** Close code for something that went wrong here, and may work again later. */
const CLOSE_ERROR = 1011;

const database = Bun.env.DATABASE_URL ? openDatabase(Bun.env.DATABASE_URL) : null;
const { routes, visitors } = setUpAccounts(Bun.env, database);
const camps = new Camps(database && new CampStore(database), visitors !== null);

async function join(socket: Socket, event: Extract<ClientEvent, { type: 'join' }>) {
  const camp = await camps.find(event.camp);
  if (!camp) {
    socket.close(CLOSE_GONE, 'There is no such camp');
    return;
  }
  // Nobody owns everyone's camp, so nobody has to wait there either
  const account = event.camp === null ? null : await socket.data.account;
  // They may have left while this took its time
  if (socket.readyState !== WebSocket.OPEN) return;
  if (!camp.hasRoomFor(account)) {
    socket.close(CLOSE_FULL, 'The camp is full');
    return;
  }
  socket.data.camp = camp;
  camp.join(socket.data.id, event, (out) => socket.send(JSON.stringify(out)), account);
}

const server = Bun.serve<SocketData>({
  hostname: Bun.env.HOST ?? 'localhost',
  port: Number(Bun.env.PORT ?? 3002),
  routes: { ...routes, ...campRoutes(camps, visitors) },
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
      if (self.upgrade(request, { data: { id: crypto.randomUUID(), account, joining: false, camp: null } })) return;
    }
    return new Response('Not found', { status: 404 });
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
        data.camp?.handle(data.id, event);
        return;
      }
      if (data.joining) return;
      data.joining = true;
      join(socket, event).catch((error: unknown) => {
        console.error('Joining a camp:', error);
        socket.close(CLOSE_ERROR, 'Try again later');
      });
    },
    close({ data }) {
      data.camp?.leave(data.id);
    },
  },
});

setInterval(() => camps.move(), 1000 / SEND_RATE);
camps.goOn();
setInterval(() => camps.goOn(), 1000);

console.log(`Game server on ${server.url}`);
