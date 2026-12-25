import { CLOSE_FULL, MAX_PLAYERS, parseClientEvent, SEND_RATE } from '@campfire/shared';

import { setUpAccounts } from './accounts';
import { Camp } from './camp';
import { CampKeeper } from './camp-keeper';
import { openDatabase } from './database';

interface SocketData {
  id: string;
  joined: boolean;
}

const camp = new Camp();
const database = Bun.env.DATABASE_URL ? openDatabase(Bun.env.DATABASE_URL) : null;
const keeper = database && new CampKeeper(camp, database, 'main');
void keeper?.update();

const server = Bun.serve<SocketData>({
  hostname: Bun.env.HOST ?? 'localhost',
  port: Number(Bun.env.PORT ?? 3002),
  routes: setUpAccounts(Bun.env, database),
  // Nobody sends more than their characters
  maxRequestBodySize: 65_536,
  fetch(request, self) {
    const { pathname } = new URL(request.url);
    if (pathname === '/health') return Response.json({ status: 'ok' });
    if (pathname === '/status') return Response.json({ players: camp.size, most: MAX_PLAYERS });
    if (pathname === '/ws' && self.upgrade(request, { data: { id: crypto.randomUUID(), joined: false } })) return;
    return new Response('Not found', { status: 404 });
  },
  websocket: {
    // Bun pings by itself. A browser that stops answering is gone after this many seconds.
    idleTimeout: 30,
    maxPayloadLength: 4096,
    message(socket, message) {
      const event = parseClientEvent(String(message));
      if (!event) return;
      if (event.type !== 'join') {
        camp.handle(socket.data.id, event);
        return;
      }
      if (socket.data.joined) return;
      if (camp.isFull) {
        socket.close(CLOSE_FULL, 'The camp is full');
        return;
      }
      socket.data.joined = true;
      camp.join(socket.data.id, event, (out) => socket.send(JSON.stringify(out)));
    },
    close(socket) {
      camp.leave(socket.data.id);
    },
  },
});

setInterval(() => {
  camp.sendMoves();
  camp.letBite();
}, 1000 / SEND_RATE);

setInterval(() => {
  camp.correctTime();
  camp.turnSeason();
  void keeper?.update();
}, 1000);

console.log(`Game server on ${server.url}`);
