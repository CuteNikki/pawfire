import { parseSave, type Save } from '@campfire/shared';

import type { Database } from './database';

/** How long someone stays signed in without coming back, in days, and after how many it starts over. */
export const SESSION_DAYS = 90;
const RENEW_AFTER = 7;

const hash = (token: string) => new Bun.CryptoHasher('sha256').update(token).digest('hex');

export interface Account {
  id: string;
  revision: number;
  save: Save | null;
}
interface Row {
  id: string;
  revision: number;
  save: unknown;
}
const read = ({ id, revision, save }: Row): Account => ({ id, revision, save: parseSave(save) });

export class Accounts {
  constructor(private database: Database) {}

  /** Finds or makes the account of someone from Discord, and gives back what goes into their cookie. */
  async signIn(discordId: string) {
    const sql = await this.database.get();
    const token = Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString('base64url');
    await sql.begin(async (step) => {
      await step`DELETE FROM sessions WHERE expires_at < now()`;
      // Changes nothing about one that's there, but only then it's returned
      const [account]: { id: string }[] = await step`
        INSERT INTO accounts (id, discord_id) VALUES (${Bun.randomUUIDv7()}, ${discordId})
        ON CONFLICT (discord_id) DO UPDATE SET discord_id = excluded.discord_id
        RETURNING id`;
      if (!account) throw new Error('The account was neither found nor made');
      await step`
        INSERT INTO sessions (token_hash, account_id, expires_at)
        VALUES (${hash(token)}, ${account.id}, now() + make_interval(days => ${SESSION_DAYS}))`;
    });
    return token;
  }

  /** Whose cookie it is, if they are still signed in. `renewed` when they now are for longer. */
  async find(token: string): Promise<(Account & { renewed: boolean }) | null> {
    const sql = await this.database.get();
    const [row]: (Row & { aging: boolean })[] = await sql`
      SELECT accounts.id, revision, save, expires_at < now() + make_interval(days => ${SESSION_DAYS - RENEW_AFTER}) AS aging
      FROM sessions JOIN accounts ON accounts.id = account_id
      WHERE token_hash = ${hash(token)} AND expires_at > now()`;
    if (!row) return null;
    if (row.aging)
      await sql`
        UPDATE sessions SET expires_at = now() + make_interval(days => ${SESSION_DAYS})
        WHERE token_hash = ${hash(token)}`;
    return { ...read(row), renewed: row.aging };
  }

  /** Saves what was made of `revision`. When there's a newer one from another device, nothing is lost: that one comes back. */
  async write(id: string, revision: number, save: Save): Promise<{ written: boolean; account: Account } | null> {
    const sql = await this.database.get();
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

  /** With everything saved in it, and on every device. */
  async remove(id: string) {
    const sql = await this.database.get();
    await sql`DELETE FROM accounts WHERE id = ${id}`;
  }
}
