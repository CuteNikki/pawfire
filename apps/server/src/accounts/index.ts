import { Accounts } from './accounts';
import { openDatabase } from './database';
import { accountRoutes, noAccounts, type Routes } from './routes';

/** Accounts need a database and an app at Discord. Without them, everyone plays as a guest. */
export function setUpAccounts(env: Record<string, string | undefined>): Routes {
  const { DATABASE_URL, DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL } = env;
  const needed = { DATABASE_URL, DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, PUBLIC_URL };
  if (!DATABASE_URL || !DISCORD_CLIENT_ID || !DISCORD_CLIENT_SECRET || !PUBLIC_URL) {
    const missing = Object.entries(needed).filter(([, value]) => !value);
    console.log(`Playing without accounts: ${missing.map(([name]) => name).join(', ')} not set`);
    return noAccounts;
  }
  const { origin } = new URL(PUBLIC_URL);
  return accountRoutes({
    accounts: new Accounts(openDatabase(DATABASE_URL)),
    discord: {
      id: DISCORD_CLIENT_ID,
      secret: DISCORD_CLIENT_SECRET,
      url: env['DISCORD_URL'] ?? 'https://discord.com',
      back: `${origin}/api/auth/discord/callback`,
    },
    origin,
  });
}
