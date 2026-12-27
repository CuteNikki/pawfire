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

/** Where someone says yes. `state` comes back with them. `asks` lets them pick another account there. */
export function signInUrl({ id, url, back }: DiscordApp, state: string, asks = false) {
  const address = new URL('/oauth2/authorize', url);
  address.search = new URLSearchParams({
    response_type: 'code',
    client_id: id,
    // Only who they are: no email address, no servers, no friends
    scope: 'identify',
    redirect_uri: back,
    state,
    // Usually doesn't ask again who said yes before
    prompt: asks ? 'consent' : 'none',
  }).toString();
  return address.href;
}

async function ask(address: string, options: RequestInit) {
  const response = await fetch(address, { ...options, signal: AbortSignal.timeout(PATIENCE) });
  if (!response.ok) throw new Error(`Discord answered ${response.status} to ${new URL(address).pathname}`);
  return (await response.json()) as Record<string, unknown>;
}

/** Someone, as Discord knows them. */
export interface DiscordUser {
  id: string;
  name: string;
  /** Discord's name for their picture. */
  avatar: string | null;
}

/** How wide pictures are, in pixels: twice what the game shows. Discord only has powers of two. */
const PICTURE = 128;

/** Where their picture is. Those without one get the same that Discord gives them. */
export const pictureOf = ({ id, avatar }: Pick<DiscordUser, 'id' | 'avatar'>) =>
  avatar
    ? `https://cdn.discordapp.com/avatars/${id}/${avatar}.png?size=${PICTURE}`
    : `https://cdn.discordapp.com/embed/avatars/${(BigInt(id) >> 22n) % 6n}.png`;

/** Whose code it is. What Discord gives out for it is only used for this one question and not kept. */
export async function discordUserOf({ id, secret, url, back }: DiscordApp, code: string) {
  const { access_token: token } = await ask(`${url}/api/oauth2/token`, {
    method: 'POST',
    headers: { Authorization: `Basic ${Buffer.from(`${id}:${secret}`).toString('base64')}` },
    body: new URLSearchParams({ grant_type: 'authorization_code', code, redirect_uri: back }),
  });
  const user = await ask(`${url}/api/users/@me`, { headers: { Authorization: `Bearer ${String(token)}` } });
  const { id: userId, global_name: shown, username, avatar } = user;
  if (typeof userId !== 'string' || !/^\d+$/.test(userId)) throw new Error('Discord told no ID');
  return {
    id: userId,
    // Not everyone has picked one to show
    name: String(shown ?? username ?? ''),
    avatar: typeof avatar === 'string' && /^\w+$/.test(avatar) ? avatar : null,
  } satisfies DiscordUser;
}
