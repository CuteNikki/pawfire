import { parseCode } from '@campfire/shared';

import type { Visitors } from '../accounts/routes';
import { addressOf } from '../address';
import type { Camps } from '../camps/camps';
import type { WrongCodes } from '../camps/wrong-codes';
import { goTo, safely, type Routes } from '../http';
import { pages } from './pages';
import type { Programs } from './programs';

/** What an invitation opens: `?camp=BCDFGH`, or nothing for everyone's camp. */
export const JOIN = '/join';
/** What the game's own address has for everyone's camp instead of a code, see `CampCalls` in the game. */
const EVERYONES = 'everyone';

/** Leads to a camp: in the program, if whoever follows the link has it open, and else in the browser. */
export function joinRoutes(
  camps: Pick<Camps, 'find'>,
  programs: Programs,
  visitors: Visitors | null,
  proxies: number,
  wrongCodes: WrongCodes,
): Routes {
  return {
    [JOIN]: {
      GET: safely(
        async (request, server) => {
          const asked = new URL(request.url).searchParams.get('camp');
          const code = parseCode(asked);
          const here = `/?camp=${asked === null ? EVERYONES : encodeURIComponent(code ?? asked)}`;
          const account = await visitors?.accountOf(request);
          if (!account || (asked !== null && !code)) return goTo(here);
          const camp = await camps.find(code);
          const address = addressOf(request, server.requestIP(request)?.address, proxies);
          if (code && wrongCodes.isOver(address)) return goTo(here);
          if (!camp && code) wrongCodes.add(address, code);
          if (!camp || !programs.goTo(account, address, { code, name: camp.about.name })) return goTo(here);
          return pages({ website: null }).onTheWay(camp.about.name, here);
        },
        // The game itself says what's wrong
        () => goTo('/'),
      ),
    },
  };
}
