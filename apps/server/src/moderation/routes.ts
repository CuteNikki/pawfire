import type { BunRequest } from 'bun';

import {
  BROWSER_HEADER,
  cleanText,
  MAX_NAME_LENGTH,
  parseBrowser,
  parseCode,
  parseMeasure,
  parseReport,
  STAFF_KINDS,
} from '@pawfire/shared';

import type { Visitor } from '../accounts/accounts';
import { countAsking, isId, readBody } from '../accounts/requests';
import type { Visitors } from '../accounts/routes';
import type { Place, Team } from '../camps/team';
import { answer, onlyFrom, safely, type Handler, type Routes } from '../http';
import type { Doors } from './kept-out';
import type { Moderation } from './moderation';

const idOf = (request: BunRequest) => {
  const { id } = (request as BunRequest<'/:id'>).params;
  return isId(id) ? id : null;
};

/** Where an answer of the history ended: a time and an id. */
const BEFORE = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{6}Z [\da-f-]{36}(?:-lift)?$/;

/** What was sent along, as an object. */
type Body = Awaited<ReturnType<typeof readBody>>;

/**
 * For those who look after the game or a camp, and for everyone to report someone. Only once all of a request is there do
 * these look who it's from and what they are, as nobody goes on with what they may not do anymore by sending it slowly.
 */
export function moderationRoutes(moderation: Moderation, doors: Doors, team: Team, visitors: Visitors): Routes {
  const { origin } = visitors;
  const isTooOften = countAsking();
  type Handle = (visitor: Visitor, request: BunRequest, body: Body) => Response | Promise<Response>;
  /** Everyone else doesn't even learn that there is something. */
  const staff =
    (handle: Handle): Handler =>
    async (request) => {
      const body = await readBody(request);
      const visitor = await visitors.visitorOf(request);
      return visitor?.role ? handle(visitor, request, body) : answer({ error: 'no such thing' }, 404);
    };
  const developer = (handle: Handle) =>
    staff((visitor, request, body) =>
      visitor.role === 'developer' ? handle(visitor, request, body) : answer({ error: 'only for developers' }, 403),
    );
  const nobody = () => answer({ error: 'nobody meant' }, 400);
  const dropGameModerator = onlyFrom(
    origin,
    developer(async (visitor, request) => {
      const id = idOf(request);
      return id && (await moderation.dropGameModerator(visitor, id)) ? answer({}) : nobody();
    }),
  );
  type HandleAt = (account: string, place: Place, request: BunRequest, body: Body) => Response | Promise<Response>;
  /** Only for the owner of a camp and those who help. `mine` is one's own, which no code looks like. */
  const atCamp =
    (handle: HandleAt): Handler =>
    async (request) => {
      const body = await readBody(request);
      const account = await visitors.accountOf(request);
      if (!account) return answer({ error: 'signed out' }, 401);
      const { code: written = '' } = (request as BunRequest<'/:code'>).params;
      const code = parseCode(written);
      const place = written === 'mine' || code ? await team.placeOf(account, code) : null;
      return place ? handle(account, place, request, body) : answer({ error: 'no such camp' }, 404);
    };

  return {
    '/api/moderation': { GET: safely(staff(async (visitor) => answer(await moderation.answer(visitor)))) },
    '/api/moderation/history': {
      GET: safely(
        staff(async (_, { url }) => {
          const { searchParams } = new URL(url);
          const kind = STAFF_KINDS.find((one) => one === searchParams.get('kind')) ?? null;
          const search = cleanText(searchParams.get('name') ?? '', MAX_NAME_LENGTH);
          const before = searchParams.get('before');
          if (before !== null && !BEFORE.test(before)) return answer({ error: 'not a place in it' }, 400);
          return answer(await moderation.history(kind, search, before));
        }),
      ),
    },
    '/api/moderation/measures': {
      POST: onlyFrom(
        origin,
        staff(async (visitor, _, body) => {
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
    '/api/moderation/game-moderators': {
      POST: onlyFrom(
        origin,
        developer(async (visitor, _, { player, name }) => {
          if (typeof player !== 'string' || typeof name !== 'string') return nobody();
          return answer({ result: await moderation.pickGameModerator(visitor, player, name) });
        }),
      ),
    },
    '/api/moderation/game-moderators/:id': { DELETE: dropGameModerator },
    // What games from before that ask for. Picking works only in newer ones, where it can't happen by accident.
    '/api/moderation/moderators/:id': { DELETE: dropGameModerator },
    '/api/reports': {
      POST: onlyFrom(origin, async (request) => {
        const body = await readBody(request);
        const from = (await visitors.accountOf(request)) ?? parseBrowser(request.headers.get(BROWSER_HEADER));
        const because = parseReport(body);
        if (!from || !because || typeof body['player'] !== 'string') return nobody();
        if (isTooOften(from)) return answer({ error: 'too often' }, 429);
        const result = await moderation.report(from, body['player'], because);
        return result === 'too many' ? answer({ error: 'too often' }, 429) : answer({ result });
      }),
    },
    '/api/camps/:code/code': {
      POST: onlyFrom(
        origin,
        atCamp(async (account, place, _, { code: seen }) => {
          const code = await team.recode(account, place, seen);
          if (code === null) return answer({ error: 'only for its owner' }, 403);
          return code === 'too often' ? answer({ error: code }, 429) : answer({ code });
        }),
      ),
    },
    '/api/camps/:code/kept-out': {
      GET: safely(atCamp(async (_, place) => answer({ keptOut: await doors.list(place) }))),
      POST: onlyFrom(
        origin,
        atCamp(async (account, place, _, { player, stays }) => {
          if (typeof player !== 'string' || typeof stays !== 'boolean') return nobody();
          return answer({ result: await doors.sendOut(account, place, player, stays) });
        }),
      ),
    },
    '/api/camps/:code/kept-out/:id': {
      DELETE: onlyFrom(
        origin,
        atCamp(async (account, place, request) => {
          const id = idOf(request);
          if (!id) return nobody();
          await doors.letIn(account, place, id);
          return answer({});
        }),
      ),
    },
    '/api/camps/:code/camp-moderators': {
      GET: safely(atCamp(async (_, place) => answer({ campModerators: await team.campModerators(place) }))),
      POST: onlyFrom(
        origin,
        atCamp(async (account, place, _, { player }) => {
          if (typeof player !== 'string') return nobody();
          return answer({ result: await team.pickCampModerator(account, place, player) });
        }),
      ),
    },
    '/api/camps/:code/camp-moderators/:id': {
      DELETE: onlyFrom(
        origin,
        atCamp(async (account, place, request) => {
          // Those who help can stop doing so
          if ((request as BunRequest<'/:id'>).params.id === 'me') {
            await team.resign(account, place);
            return answer({});
          }
          const id = idOf(request);
          return id && (await team.dropCampModerator(account, place, id)) ? answer({}) : nobody();
        }),
      ),
    },
    '/api/camps/:code/history': {
      GET: safely(
        atCamp(async (_, place, { url }) => {
          const before = new URL(url).searchParams.get('before');
          if (before !== null && !isId(before)) return answer({ error: 'not a place in it' }, 400);
          return answer(await team.read(place, before));
        }),
      ),
    },
  };
}
