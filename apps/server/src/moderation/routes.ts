import type { BunRequest } from 'bun';

import { BROWSER_HEADER, parseBrowser, parseMeasure, parseReport } from '@campfire/shared';

import type { Visitor } from '../accounts/accounts';
import { countAsking, isId, readBody, signedIn } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import type { Camps } from '../camps/camps';
import { answer, onlyFrom, safely, type Handler, type Routes } from '../http';
import type { Doors } from './kept-out';
import type { Moderation } from './moderation';

const idOf = (request: BunRequest) => {
  const { id } = (request as BunRequest<'/:id'>).params;
  return isId(id) ? id : null;
};

/** For those who look after the game, for owners at their camp, and for everyone to report someone. */
export function moderationRoutes(moderation: Moderation, doors: Doors, camps: Camps, visitors: Visitors): Routes {
  const { origin } = visitors;
  const isTooOften = countAsking();
  type Handle = (visitor: Visitor, request: BunRequest) => Response | Promise<Response>;
  /** Everyone else doesn't even learn that there is something. */
  const staff =
    (handle: Handle): Handler =>
    async (request) => {
      const visitor = await visitors.visitorOf(request);
      return visitor?.role ? handle(visitor, request) : answer({ error: 'no such thing' }, 404);
    };
  const developer = (handle: Handle) =>
    staff((visitor, request) =>
      visitor.role === 'developer' ? handle(visitor, request) : answer({ error: 'only for developers' }, 403),
    );
  const nobody = () => answer({ error: 'nobody meant' }, 400);

  return {
    '/api/moderation': { GET: safely(staff(async (visitor) => answer(await moderation.answer(visitor)))) },
    '/api/moderation/measures': {
      POST: onlyFrom(
        origin,
        staff(async (visitor, request) => {
          const body = await readBody(request);
          const { player, report } = body;
          const asked = parseMeasure(body);
          if (!asked) return answer({ error: 'not a measure' }, 400);
          const target = typeof player === 'string' ? { player } : isId(report) ? { report } : null;
          return target ? answer({ result: await moderation.measure(visitor, asked, target) }) : nobody();
        }),
      ),
    },
    '/api/moderation/measures/:id': {
      DELETE: onlyFrom(
        origin,
        staff(async (visitor, request) => {
          const id = idOf(request);
          return id && (await moderation.lift(visitor, id)) ? answer({}) : answer({ error: 'no such ban' }, 404);
        }),
      ),
    },
    '/api/moderation/reports/:id': {
      DELETE: onlyFrom(
        origin,
        staff(async (visitor, request) => {
          const id = idOf(request);
          if (!id) return nobody();
          await moderation.handleReport(visitor, id);
          return answer({});
        }),
      ),
    },
    '/api/moderation/reports/:id/sound': {
      GET: safely(
        staff(async (_, request) => {
          const id = idOf(request);
          const sound = id && (await moderation.soundOf(id));
          if (!sound) return answer({ error: 'no such thing' }, 404);
          return new Response(sound, { headers: { 'Content-Type': 'audio/wav', 'Cache-Control': 'no-store' } });
        }),
      ),
    },
    '/api/moderation/moderators': {
      POST: onlyFrom(
        origin,
        developer(async (_, request) => {
          const { player } = await readBody(request);
          if (typeof player !== 'string') return nobody();
          return answer({ result: (await moderation.appoint(player)) ? 'done' : 'guest' });
        }),
      ),
    },
    '/api/moderation/moderators/:id': {
      DELETE: onlyFrom(
        origin,
        developer(async (_, request) => {
          const id = idOf(request);
          if (!id) return nobody();
          await moderation.setModerator(id, false);
          return answer({});
        }),
      ),
    },
    '/api/reports': {
      POST: onlyFrom(origin, async (request) => {
        const from = (await visitors.accountOf(request)) ?? parseBrowser(request.headers.get(BROWSER_HEADER));
        const body = await readBody(request);
        const because = parseReport(body);
        if (!from || !because || typeof body['player'] !== 'string') return nobody();
        if (isTooOften(from)) return answer({ error: 'too often' }, 429);
        return answer({ result: await moderation.report(from, body['player'], because) });
      }),
    },
    '/api/camps/mine/kept-out': {
      GET: safely(signedIn(visitors, async (account) => answer({ keptOut: await doors.list(account) }))),
      POST: onlyFrom(
        origin,
        signedIn(visitors, async (account, request) => {
          const { player, stays } = await readBody(request);
          if (typeof player !== 'string' || typeof stays !== 'boolean') return nobody();
          const code = (await camps.ownedBy(account))?.code;
          const camp = code ? await camps.find(code) : null;
          return answer({ result: camp ? await doors.sendOut(account, camp, player, stays) : 'gone' });
        }),
      ),
    },
    '/api/camps/mine/kept-out/:id': {
      DELETE: onlyFrom(
        origin,
        signedIn(visitors, async (account, request) => {
          const id = idOf(request);
          if (!id) return nobody();
          await doors.letIn(account, id);
          return answer({});
        }),
      ),
    },
  };
}
