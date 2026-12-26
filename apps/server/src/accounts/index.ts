import type { Database } from '../database';
import type { Routes } from '../http';
import { Accounts } from './accounts';
import { accountRoutes, noAccounts, type Agreed, type Visitors } from './routes';

/** The IDs at Discord of those who run the game, separated by commas or spaces. */
export const readDevelopers = (list = '') => new Set(list.split(/[\s,]+/).filter(Boolean));

/**
 * Accounts need a database and an app at Discord. Without them, everyone plays as a guest. With `onAgreed`, players are
 * asked whether they agree to being recorded, and it hears what they say.
 */
export function setUpAccounts(
  env: Record<string, string | undefined>,
  database: Database | null,
  onAgreed: Agreed | null = null,
): { routes: Routes; visitors: Visitors | null } {
  const { DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL } = env;
  const needed = { DATABASE_URL: database, DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL };
  if (!database || !DISCORD_CLIENT_ID || !DISCORD_CLIENT_SECRET || !PUBLIC_URL) {
    const missing = Object.entries(needed).filter(([, value]) => !value);
    console.log(`Playing without accounts: ${missing.map(([name]) => name).join(', ')} not set`);
    return { routes: noAccounts, visitors: null };
  }
  const { origin } = new URL(PUBLIC_URL);
  return accountRoutes({
    accounts: new Accounts(database, readDevelopers(env['DEVELOPERS'])),
    discord: {
      id: DISCORD_CLIENT_ID,
      secret: DISCORD_CLIENT_SECRET,
      url: env['DISCORD_URL'] ?? 'https://discord.com',
      back: `${origin}/api/auth/discord/callback`,
    },
    origin,
    onAgreed,
  });
}
