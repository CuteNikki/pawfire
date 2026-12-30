import type { Database } from '../database';
import type { Routes } from '../http';
import { Accounts, type Ids } from './accounts';
import { accountRoutes, noAccounts, type Sessions } from './routes';

/** The IDs at Discord of those who run the game, separated by commas or spaces. */
export const readDevelopers = (list = '') => new Set(list.split(/[\s,]+/).filter(Boolean));

/** Accounts need a database and an app at Discord. Without them, everyone plays as a guest. Signing in with Steam is on top of that. */
export function setUpAccounts(
  env: Record<string, string | undefined>,
  database: Database | null,
  onRemoved: (account: string) => void = () => {},
  onConnected: (ids: Ids & { id: string }) => void = () => {},
  onDisconnected: (account: string) => void = () => {},
  onSignedOut: (session: string) => void = () => {},
): { routes: Routes; visitors: Sessions | null } {
  const { DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL } = env;
  const needed = { DATABASE_URL: database, DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL };
  if (!database || !DISCORD_CLIENT_ID || !DISCORD_CLIENT_SECRET || !PUBLIC_URL) {
    const missing = Object.entries(needed).filter(([, value]) => !value);
    console.log(`Playing without accounts: ${missing.map(([name]) => name).join(', ')} not set`);
    return { routes: noAccounts, visitors: null };
  }
  const { origin } = new URL(PUBLIC_URL);
  const { STEAM_APP_ID, STEAM_KEY } = env;
  return accountRoutes({
    accounts: new Accounts(database, readDevelopers(env['DEVELOPERS'])),
    discord: {
      id: DISCORD_CLIENT_ID,
      secret: DISCORD_CLIENT_SECRET,
      url: env['DISCORD_URL'] ?? 'https://discord.com',
      back: `${origin}/api/auth/discord/callback`,
    },
    steam:
      STEAM_APP_ID && STEAM_KEY
        ? { id: STEAM_APP_ID, key: STEAM_KEY, url: env['STEAM_URL'] ?? 'https://partner.steam-api.com' }
        : null,
    origin,
    website: env['SITE_URL'] ? new URL(env['SITE_URL']).origin : null,
    proxies: Number(env['PROXIES'] ?? 0),
    onRemoved,
    onConnected,
    onDisconnected,
    onSignedOut,
  });
}
