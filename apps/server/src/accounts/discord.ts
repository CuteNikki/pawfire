/** How long Discord may take to answer, in ms. */
const PATIENCE = 8000;

export interface DiscordApp {
  id: string;
  secret: string;
  /** Where Discord is, or something that acts like it in a test. */
  url: string;
  /** Where people come back to. The same address has to be in the app's settings at Discord. */
  back: string;
}

/** Where someone says yes. `state` comes back with them. */
export function signInUrl({ id, url, back }: DiscordApp, state: string) {
  const address = new URL('/oauth2/authorize', url);
  address.search = new URLSearchParams({
    response_type: 'code',
    client_id: id,
    // Only who they are: no email address, no servers, no friends
    scope: 'identify',
    redirect_uri: back,
    state,
    // Doesn't ask again who said yes before
    prompt: 'none',
  }).toString();
  return address.href;
}

async function ask(address: string, options: RequestInit) {
  const response = await fetch(address, { ...options, signal: AbortSignal.timeout(PATIENCE) });
  if (!response.ok) throw new Error(`Discord answered ${response.status} to ${new URL(address).pathname}`);
  return (await response.json()) as Record<string, unknown>;
}

/** Whose code it is. What Discord gives out for it is only used for this one question and not kept. */
export async function discordIdOf({ id, secret, url, back }: DiscordApp, code: string) {
  const { access_token: token } = await ask(`${url}/api/oauth2/token`, {
    method: 'POST',
    headers: { Authorization: `Basic ${Buffer.from(`${id}:${secret}`).toString('base64')}` },
    body: new URLSearchParams({ grant_type: 'authorization_code', code, redirect_uri: back }),
  });
  const user = await ask(`${url}/api/users/@me`, { headers: { Authorization: `Bearer ${String(token)}` } });
  if (typeof user['id'] !== 'string' || !/^\d+$/.test(user['id'])) throw new Error('Discord told no ID');
  return user['id'];
}
