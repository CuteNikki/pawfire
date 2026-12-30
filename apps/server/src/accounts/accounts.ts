import { SQL } from 'bun';

import {
  keepUnknown,
  parsePrivacy,
  parseSave,
  type Person,
  type Privacy,
  type Role,
  type Save,
} from '@campfire/shared';

import type { Database } from '../database';
import { dataOf } from './data';
import { pictureOf, type DiscordUser } from './discord';
import { holdIds } from './ids';

/** How long someone stays signed in without coming back, in days, and after how many it starts over. */
export const SESSION_DAYS = 90;
const RENEW_AFTER = 7;

/** What a session is kept as, and told apart by, for nobody to get in with it. */
export const hash = (token: string) => new Bun.CryptoHasher('sha256').update(token).digest('hex');
const newToken = () => Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');

export interface Account {
  id: string;
  revision: number;
  save: Save | null;
}
/** What Discord and Steam know someone by, which stays the same when they delete their account and come back. They have one or both. */
export interface Ids {
  discordId: string | null;
  steamId: string | null;
}
/** How connecting an account went: `taken` if whom it's about has another one, and `other` if this one has somebody else already. */
export type Connected = 'done' | 'taken' | 'other';
/** The same for disconnecting: `last` if there's no other way into the account, and `banned` while a ban is on. */
export type Disconnected = 'done' | 'last' | 'banned';
/** Whoever is signed in, as far as the rest of the server needs to know. */
export interface Visitor extends Ids {
  id: string;
  role: Role | null;
}
interface Row {
  id: string;
  revision: number;
  save: unknown;
}
interface Discord {
  discord_id: string | null;
  discord_name: string | null;
  discord_avatar: string | null;
}
const personOf = ({ discord_id: id, discord_name: name, discord_avatar: avatar }: Discord): Person | null =>
  id && name ? { name, picture: pictureOf({ id, avatar }) } : null;
/** What the database calls it when there's one already. */
const isTaken = (error: unknown) => error instanceof SQL.PostgresError && error.errno === '23505';
const read = ({ id, revision, save }: Row): Account => ({ id, revision, save: parseSave(save) });

export class Accounts {
  /** `developers` are their IDs at Discord. */
  constructor(
    private database: Database,
    private developers: ReadonlySet<string> = new Set(),
  ) {}

  /** Finds or makes the account of someone from Discord, notes who they are there now, and gives back what goes into their cookie. */
  signIn({ id: discordId, name, avatar }: DiscordUser) {
    return this.begin(
      (step) => step`
        INSERT INTO accounts (id, discord_id, discord_name, discord_avatar)
        VALUES (${Bun.randomUUIDv7()}, ${discordId}, ${name}, ${avatar})
        ON CONFLICT (discord_id) DO UPDATE
        SET discord_name = excluded.discord_name, discord_avatar = excluded.discord_avatar
        RETURNING id`,
    );
  }

  /** The same for someone from Steam. */
  signInFromSteam(steamId: string) {
    return this.begin(
      (step) => step`
        INSERT INTO accounts (id, steam_id) VALUES (${Bun.randomUUIDv7()}, ${steamId})
        ON CONFLICT (steam_id) DO UPDATE SET steam_id = excluded.steam_id
        RETURNING id`,
    );
  }

  private async begin(find: (step: SQL) => Promise<{ id: string }[]>) {
    const sql = await this.database.get();
    const token = newToken();
    await sql.begin(async (step) => {
      await step`DELETE FROM sessions WHERE expires_at < now()`;
      const [account] = await find(step);
      if (!account) throw new Error('The account was neither found nor made');
      await step`
        INSERT INTO sessions (token_hash, account_id, expires_at)
        VALUES (${hash(token)}, ${account.id}, now() + make_interval(days => ${SESSION_DAYS}))`;
    });
    return token;
  }

  /** Signs in to an account on one more device, after its player has allowed that. Null if it's gone by now. */
  async signInTo(id: string) {
    const sql = await this.database.get();
    const token = newToken();
    const [session]: unknown[] = await sql`
      INSERT INTO sessions (token_hash, account_id, expires_at)
      SELECT ${hash(token)}, id, now() + make_interval(days => ${SESSION_DAYS}) FROM accounts WHERE id = ${id}
      RETURNING account_id`;
    return session ? token : null;
  }

  /** Lets someone sign in to their account from Discord as well. */
  connectDiscord(account: string, { id: discordId, name, avatar }: DiscordUser) {
    return this.connect(
      account,
      { discordId },
      (step) => step`
        UPDATE accounts SET discord_id = ${discordId}, discord_name = ${name}, discord_avatar = ${avatar}
        WHERE id = ${account} AND (discord_id IS NULL OR discord_id = ${discordId})
        RETURNING discord_id, steam_id`,
    );
  }

  /** Lets someone sign in to their account from Steam as well. */
  connectSteam(account: string, steamId: string) {
    return this.connect(
      account,
      { steamId },
      (step) => step`
        UPDATE accounts SET steam_id = ${steamId}
        WHERE id = ${account} AND (steam_id IS NULL OR steam_id = ${steamId})
        RETURNING discord_id, steam_id`,
    );
  }

  /**
   * Two accounts never become one: if there's one already, nothing changes. What was done about someone counts for both from then on,
   * or deleting the account and coming back from the other place would end a ban.
   */
  private async connect(
    account: string,
    { discordId = null, steamId = null }: Partial<Ids>,
    change: (step: SQL) => Promise<{ discord_id: string | null; steam_id: string | null }[]>,
  ): Promise<{ result: Connected; ids: Ids | null }> {
    const sql = await this.database.get();
    try {
      return await sql.begin(async (step) => {
        await holdIds(step);
        const [other]: unknown[] = await step`
          SELECT 1 FROM accounts WHERE (discord_id = ${discordId} OR steam_id = ${steamId}) AND id <> ${account}`;
        if (other) return { result: 'taken', ids: null };
        const [mine] = await change(step);
        if (!mine) return { result: 'other', ids: null };
        const ids = { discordId: mine.discord_id, steamId: mine.steam_id };
        if (ids.discordId !== null && ids.steamId !== null) {
          await step`UPDATE measures SET steam_id = ${ids.steamId} WHERE discord_id = ${ids.discordId} AND steam_id IS NULL`;
          await step`UPDATE measures SET discord_id = ${ids.discordId} WHERE steam_id = ${ids.steamId} AND discord_id IS NULL`;
          await step`UPDATE reports SET steam_id = ${ids.steamId} WHERE discord_id = ${ids.discordId} AND steam_id IS NULL`;
          await step`UPDATE reports SET discord_id = ${ids.discordId} WHERE steam_id = ${ids.steamId} AND discord_id IS NULL`;
        }
        return { result: 'done', ids };
      });
    } catch (error) {
      // They have just signed in from there for the first time, somewhere else
      if (isTaken(error)) return { result: 'taken', ids: null };
      throw error;
    }
  }

  /**
   * Nobody signs in to the account from there anymore. Everything in it stays, and so do those who are signed in. Bans have both IDs, and
   * keep them. Not while one is on: someone could go on with their account and an ID that it doesn't know, after disconnecting one after
   * the other. Null if the account is gone.
   */
  async disconnect(account: string, place: 'discord' | 'steam'): Promise<Disconnected | null> {
    const sql = await this.database.get();
    return sql.begin(async (step) => {
      await holdIds(step);
      const [mine]: { discord_id: string | null; steam_id: string | null }[] = await step`
        SELECT discord_id, steam_id FROM accounts WHERE id = ${account} FOR UPDATE`;
      if (!mine) return null;
      const { discord_id: discordId, steam_id: steamId } = mine;
      // Another device was faster
      if ((place === 'discord' ? discordId : steamId) === null) return 'done';
      if (discordId === null || steamId === null) return 'last';
      const [ban]: unknown[] = await step`
        SELECT 1 FROM measures WHERE (discord_id = ${discordId} OR steam_id = ${steamId}) AND measure IN ('chat', 'voice', 'game')
          AND lifted_at IS NULL AND (until IS NULL OR until > now())`;
      if (ban) return 'banned';
      if (place === 'steam') await step`UPDATE accounts SET steam_id = NULL WHERE id = ${account}`;
      else
        await step`UPDATE accounts SET discord_id = NULL, discord_name = NULL, discord_avatar = NULL WHERE id = ${account}`;
      return 'done';
    });
  }

  /** Whose cookie it is, if they are still signed in. `renewed` when they now are for longer. */
  async find(
    token: string,
  ): Promise<(Account & Visitor & { person: Person | null; privacy: Privacy; renewed: boolean }) | null> {
    const sql = await this.database.get();
    const [row]: (Row &
      Discord & { steam_id: string | null; privacy: unknown; aging: boolean; is_moderator: boolean })[] = await sql`
      SELECT accounts.id, revision, save, privacy, discord_id, steam_id, discord_name, discord_avatar, is_moderator,
        expires_at < now() + make_interval(days => ${SESSION_DAYS - RENEW_AFTER}) AS aging
      FROM sessions JOIN accounts ON accounts.id = account_id
      WHERE token_hash = ${hash(token)} AND expires_at > now()`;
    if (!row) return null;
    if (row.aging)
      await sql`
        UPDATE sessions SET expires_at = now() + make_interval(days => ${SESSION_DAYS})
        WHERE token_hash = ${hash(token)}`;
    const { discord_id: discordId, steam_id: steamId } = row;
    return {
      ...read(row),
      discordId,
      steamId,
      // Never by an ID at Steam: those are numbers too, and could be somebody else's at Discord
      role: discordId !== null && this.developers.has(discordId) ? 'developer' : row.is_moderator ? 'moderator' : null,
      person: personOf(row),
      privacy: parsePrivacy(row.privacy),
      renewed: row.aging,
    };
  }

  /**
   * Saves what was made of `revision`. When there's a newer one from another device, nothing is lost: that one comes back. `knows` is
   * which looks the game knew that made it, as others stay as they were.
   */
  async write(
    id: string,
    revision: number,
    sent: Save,
    knows: unknown,
  ): Promise<{ written: boolean; account: Account } | null> {
    const sql = await this.database.get();
    // If another one is saved right after this, nothing is written below
    const [before]: Row[] =
      await sql`SELECT id, revision, save FROM accounts WHERE id = ${id} AND revision = ${revision}`;
    const save = keepUnknown(before ? read(before).save : null, sent, knows);
    const [written]: Row[] = await sql`
      UPDATE accounts SET save = ${JSON.stringify(save)}::text::jsonb, revision = revision + 1, saved_at = now()
      WHERE id = ${id} AND revision = ${revision}
      RETURNING id, revision, save`;
    if (written) return { written: true, account: read(written) };
    const [current]: Row[] = await sql`SELECT id, revision, save FROM accounts WHERE id = ${id}`;
    return current ? { written: false, account: read(current) } : null;
  }

  async signOut(token: string) {
    const sql = await this.database.get();
    await sql`DELETE FROM sessions WHERE token_hash = ${hash(token)}`;
  }

  /** Which of these, by their hashes, nobody is signed in with anymore. */
  async ended(sessions: string[]) {
    const sql = await this.database.get();
    const on: { token_hash: string }[] = await sql`
      SELECT token_hash FROM sessions
      WHERE token_hash IN (SELECT jsonb_array_elements_text(${JSON.stringify(sessions)}::text::jsonb)) AND expires_at > now()`;
    const still = new Set(on.map((row) => row.token_hash));
    return sessions.filter((session) => !still.has(session));
  }

  /** Everything that's stored about whose it is. */
  async dataOf(id: string) {
    return dataOf(await this.database.get(), id);
  }

  /** With everything saved in it, and on every device. */
  async remove(id: string) {
    const sql = await this.database.get();
    await sql`DELETE FROM accounts WHERE id = ${id}`;
  }
}
