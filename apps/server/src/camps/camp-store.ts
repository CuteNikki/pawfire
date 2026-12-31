import {
  newCode,
  parseSavedLook,
  type CampAbout,
  type CampDetails,
  type CampModerator,
  type IslandSize,
  type Sky,
  type Tag,
} from '@pawfire/shared';

import type { Database } from '../database';
import { campNameIn, nameIn } from '../words/names';

/** In place of a code, which can't look like this. */
const EVERYONES = 'everyone';

export interface StoredCamp {
  id: string;
  owner: string;
  /** The accounts of those who help. */
  campModerators: string[];
  about: CampAbout;
  /** Without what an older server didn't know about yet. Its times are on the calendar's clock. */
  sky: Partial<Sky>;
}
/** Only this server writes them. */
interface Row {
  id: string;
  code: string;
  owner_id: string;
  name: string;
  is_public: boolean;
  accounts_only: boolean;
  voice: boolean;
  size: number;
  tags: Tag[];
  island: IslandSize;
  /** As text, since it could be larger than a number. */
  seed: string;
  sky: Partial<Sky>;
  camp_moderators?: string[] | null;
}
const read = ({
  id,
  code,
  owner_id,
  name,
  is_public,
  accounts_only,
  voice,
  size,
  tags,
  island,
  seed,
  sky,
  camp_moderators,
}: Row): StoredCamp => ({
  id,
  owner: owner_id,
  campModerators: camp_moderators ?? [],
  about: {
    code,
    name: campNameIn(name),
    isPublic: is_public,
    accountsOnly: accounts_only,
    voice,
    size,
    tags,
    island,
    seed: Number(seed),
  },
  sky,
});

/** The camps in the database. */
export class CampStore {
  constructor(private database: Database) {}

  async everyones(): Promise<Pick<StoredCamp, 'about' | 'sky'> | null> {
    const sql = await this.database.get();
    const [row]: Row[] = await sql`SELECT * FROM camps WHERE code = ${EVERYONES}`;
    return row ? read(row) : null;
  }

  async saveEveryones({ name, isPublic, accountsOnly, voice, size, tags, island, seed }: CampDetails, sky: Sky) {
    const sql = await this.database.get();
    await sql`
      INSERT INTO camps (code, name, is_public, accounts_only, voice, size, tags, island, seed, sky)
      VALUES (${EVERYONES}, ${name}, ${isPublic}, ${accountsOnly}, ${voice}, ${size},
        ${JSON.stringify(tags)}::text::jsonb, ${island}, ${seed}, ${JSON.stringify(sky)}::text::jsonb)
      ON CONFLICT (code) DO UPDATE SET name = excluded.name, accounts_only = excluded.accounts_only,
        voice = excluded.voice, size = excluded.size, tags = excluded.tags, sky = excluded.sky, saved_at = now()`;
  }

  async byCode(code: string) {
    const sql = await this.database.get();
    const [row]: Row[] = await sql`
      SELECT *, (SELECT json_agg(account) FROM camp_moderators WHERE camp = camps.id) AS camp_moderators
      FROM camps WHERE code = ${code} AND owner_id IS NOT NULL`;
    return row ? read(row) : null;
  }

  async byOwner(account: string) {
    const sql = await this.database.get();
    const [row]: Row[] = await sql`SELECT * FROM camps WHERE owner_id = ${account}`;
    return row ? read(row) : null;
  }

  /** Makes someone's camp, or returns null if they have one already. */
  async create(
    account: string,
    { name, isPublic, accountsOnly, voice, size, tags, island, seed }: CampDetails,
    sky: Sky,
  ) {
    const sql = await this.database.get();
    // Another code, in case there already is a camp with the first one
    for (;;) {
      const [row]: Row[] = await sql`
        INSERT INTO camps (code, owner_id, name, is_public, accounts_only, voice, size, tags, island, seed, sky)
        VALUES (${newCode()}, ${account}, ${name}, ${isPublic}, ${accountsOnly}, ${voice}, ${size},
          ${JSON.stringify(tags)}::text::jsonb, ${island}, ${seed}, ${JSON.stringify(sky)}::text::jsonb)
        ON CONFLICT DO NOTHING
        RETURNING *`;
      if (row) return read(row);
      if (await this.byOwner(account)) return null;
    }
  }

  async save(id: string, { name, isPublic, accountsOnly, voice, size, tags, island, seed }: CampDetails, sky: Sky) {
    const sql = await this.database.get();
    await sql`
      UPDATE camps SET name = ${name}, is_public = ${isPublic}, accounts_only = ${accountsOnly}, voice = ${voice},
        size = ${size}, tags = ${JSON.stringify(tags)}::text::jsonb, island = ${island}, seed = ${seed},
        sky = ${JSON.stringify(sky)}::text::jsonb, saved_at = now()
      WHERE id = ${id}`;
  }

  /** Gives a camp another code, made just like its first one. Null if there is no such camp anymore. */
  async recode(id: string) {
    const sql = await this.database.get();
    // Another one, in case there already is a camp with the first one
    for (;;) {
      const code = newCode();
      const changed: unknown[] = await sql`
        UPDATE camps SET code = ${code} WHERE id = ${id} AND NOT EXISTS (SELECT 1 FROM camps WHERE code = ${code})
        RETURNING id`;
      if (changed.length) return code;
      const there: unknown[] = await sql`SELECT 1 FROM camps WHERE id = ${id}`;
      if (!there.length) return null;
    }
  }

  /** Those who help with a camp, in the order they were picked. Their accounts are only for the server. */
  async campModerators(camp: string): Promise<(CampModerator & { account: string })[]> {
    const sql = await this.database.get();
    const rows: { id: string; account: string; name: string | null; look: unknown }[] = await sql`
      SELECT camp_moderators.id, account, save->>'name' AS name, save->'look' AS look
      FROM camp_moderators JOIN accounts ON accounts.id = account
      WHERE camp = ${camp} ORDER BY camp_moderators.created_at`;
    return rows.map(({ id, account, name, look }) => ({ id, account, name: nameIn(name), look: parseSavedLook(look) }));
  }

  /** Has someone help with a camp, one after the other, so that there are never more than `most`. */
  async addCampModerator(camp: string, account: string, most: number): Promise<'added' | 'there' | 'full'> {
    const sql = await this.database.get();
    return sql.begin(async (step) => {
      await step`SELECT 1 FROM camps WHERE id = ${camp} FOR UPDATE`;
      const [row]: { count: number; is_there: boolean }[] = await step`
        SELECT count(*)::integer AS count, coalesce(bool_or(account = ${account}), false) AS is_there
        FROM camp_moderators WHERE camp = ${camp}`;
      if (row?.is_there) return 'there';
      if (!row || row.count >= most) return 'full';
      await step`INSERT INTO camp_moderators (camp, account) VALUES (${camp}, ${account})`;
      return 'added';
    });
  }

  /** Whether they were one until now. */
  async removeCampModerator(camp: string, account: string) {
    const sql = await this.database.get();
    const gone: unknown[] = await sql`
      DELETE FROM camp_moderators WHERE camp = ${camp} AND account = ${account} RETURNING id`;
    return gone.length > 0;
  }
}
