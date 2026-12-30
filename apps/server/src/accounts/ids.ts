import type { SQL } from 'bun';

import type { Ids } from './accounts';

/** Any number, as long as every server takes the same: see MIGRATING in `database.ts`. */
const CHANGING = 7_291_534;

/**
 * Until the end of this transaction, nobody else connects an account to somebody or writes down whom something is about. Both read what the
 * other one writes, so that a ban at the very same moment would miss one of the IDs.
 */
export const holdIds = (step: SQL) => step`SELECT pg_advisory_xact_lock(${CHANGING})`;

/** With the other ID, if whoever it is has connected that. Only good while they are held. */
export async function wholeIds(step: SQL, { discordId, steamId }: Ids): Promise<Ids> {
  if ((discordId === null) === (steamId === null)) return { discordId, steamId };
  const [found]: { discord_id: string | null; steam_id: string | null }[] = await step`
    SELECT discord_id, steam_id FROM accounts WHERE discord_id = ${discordId} OR steam_id = ${steamId}`;
  return { discordId: discordId ?? found?.discord_id ?? null, steamId: steamId ?? found?.steam_id ?? null };
}
