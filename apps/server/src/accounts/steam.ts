/** How long Steam may take to answer, in ms. */
const PATIENCE = 8000;
/** Whom the game has asked Steam for a ticket for, as in `steam_line.gd`. Tickets for anyone else are no good here. */
const IDENTITY = 'pawfire';
/** What tickets look like: bytes as hex, and never more than Steam makes them. */
const TICKET = /^(?:[\da-f]{2}){16,2560}$/i;
/** Accounts of people at Steam, as it writes them. */
const STEAM_ID = /^\d{17}$/;

export interface SteamApp {
  /** Which app it is there. Tickets are only for that one. */
  id: string;
  /** What lets this server ask about tickets, for publishers only. */
  key: string;
  /** Where Steam answers, or something that acts like it in a test. */
  url: string;
}

export const isTicket = (value: unknown): value is string => typeof value === 'string' && TICKET.test(value);

/** Steam couldn't be asked, which says nothing about the ticket. Its words are safe to write down. */
export class SteamProblem extends Error {}

/** Whose ticket it is, by their ID at Steam. Null if it isn't a good one, or not for this game. */
export async function steamIdOf({ id, key, url }: SteamApp, ticket: string) {
  const address = new URL('/ISteamUserAuth/AuthenticateUserTicket/v1/', url);
  address.search = new URLSearchParams({ appid: id, ticket, identity: IDENTITY }).toString();
  // The key isn't in the address, as that may end up in what's written down about errors, and neither may the ticket
  const response = await fetch(address, {
    headers: { 'x-webapi-key': key },
    redirect: 'error',
    signal: AbortSignal.timeout(PATIENCE),
  }).catch(() => null);
  if (!response) throw new SteamProblem("Steam didn't answer");
  if (!response.ok) throw new SteamProblem(`Steam answered ${response.status} to a ticket`);
  const said = (await response.json().catch(() => {
    throw new SteamProblem("Steam's answer to a ticket broke off, or wasn't one");
  })) as { response?: { params?: { result?: unknown; steamid?: unknown } } } | null;
  const about = said?.response?.params;
  // Someone who plays with a game of their family is still themselves: `ownersteamid` would be whose game it is
  const steamId = about?.result === 'OK' ? about.steamid : null;
  return typeof steamId === 'string' && STEAM_ID.test(steamId) ? steamId : null;
}
