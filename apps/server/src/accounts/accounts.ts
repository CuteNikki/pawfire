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

/** How long someone stays signed in without coming back, in days, and after how many it starts over. */
export const SESSION_DAYS = 90;
const RENEW_AFTER = 7;

const hash = (token: string) => new Bun.CryptoHasher('sha256').update(token).digest('hex');
const newToken = () => Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');

export interface Account {
  id: string;
  revision: number;
  save: Save | null;
}
/** Whoever is signed in, as far as the rest of the server needs to know. */
export interface Visitor {
  id: string;
  /** What Discord knows them by, which stays the same when they delete their account and come back. */
  discordId: string;
  role: Role | null;
}
interface Row {
  id: string;
  revision: number;
  save: unknown;
}
interface Discord {
  discord_id: string;
  discord_name: string | null;
  discord_avatar: string | null;
}
const personOf = ({ discord_id: id, discord_name: name, discord_avatar: avatar }: Discord): Person | null =>
  name ? { name, picture: pictureOf({ id, avatar }) } : null;
const read = ({ id, revision, save }: Row): Account => ({ id, revision, save: parseSave(save) });

export class Accounts {
  /** `developers` are their IDs at Discord. */
  constructor(
    private database: Database,
    private developers: ReadonlySet<string> = new Set(),
  ) {}

  /** Finds or makes the account of someone from Discord, notes who they are there now, and gives back what goes into their cookie. */
  async signIn({ id: discordId, name, avatar }: DiscordUser) {
    const sql = await this.database.get();
    const token = newToken();
    await sql.begin(async (step) => {
      await step`DELETE FROM sessions WHERE expires_at < now()`;
      const [account]: { id: string }[] = await step`
        INSERT INTO accounts (id, discord_id, discord_name, discord_avatar)
        VALUES (${Bun.randomUUIDv7()}, ${discordId}, ${name}, ${avatar})
        ON CONFLICT (discord_id) DO UPDATE
        SET discord_name = excluded.discord_name, discord_avatar = excluded.discord_avatar
        RETURNING id`;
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

  /** Whose cookie it is, if they are still signed in. `renewed` when they now are for longer. */
  async find(
    token: string,
  ): Promise<(Account & Visitor & { person: Person | null; privacy: Privacy; renewed: boolean }) | null> {
    const sql = await this.database.get();
    const [row]: (Row & Discord & { privacy: unknown; aging: boolean; is_moderator: boolean })[] = await sql`
      SELECT accounts.id, revision, save, privacy, discord_id, discord_name, discord_avatar, is_moderator,
        expires_at < now() + make_interval(days => ${SESSION_DAYS - RENEW_AFTER}) AS aging
      FROM sessions JOIN accounts ON accounts.id = account_id
      WHERE token_hash = ${hash(token)} AND expires_at > now()`;
    if (!row) return null;
    if (row.aging)
      await sql`
        UPDATE sessions SET expires_at = now() + make_interval(days => ${SESSION_DAYS})
        WHERE token_hash = ${hash(token)}`;
    const { discord_id: discordId } = row;
    return {
      ...read(row),
      discordId,
      role: this.developers.has(discordId) ? 'developer' : row.is_moderator ? 'moderator' : null,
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
