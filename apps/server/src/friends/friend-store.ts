import {
  cleanText,
  MAX_NAME_LENGTH,
  MOST_FRIENDS,
  parsePrivacy,
  parseSavedLook,
  type AskResult,
  type Look,
  type Privacy,
} from '@campfire/shared';

import type { Database } from '../database';

type State = 'asked' | 'friends' | 'declined' | 'dropped';

/** Two people, as one of them sees it. */
export interface Tie {
  id: string;
  /** The other one's. */
  account: string;
  name: string;
  look: Look | null;
  kind: 'friend' | 'asking' | 'asked' | 'blocked';
}
interface Row {
  id: string;
  account: string;
  name: string | null;
  look: unknown;
  kind: Tie['kind'];
}

/** For someone who hasn't saved a character yet. */
const NAMELESS = 'Someone';

/** Who is friends with whom, in the database. */
export class FriendStore {
  constructor(private database: Database) {}

  /** Everyone someone has to do with, without those they said no to. */
  async of(account: string): Promise<Tie[]> {
    const sql = await this.database.get();
    const rows: Row[] = await sql`
      WITH ties AS (
        SELECT id, asked AS other, CASE state WHEN 'friends' THEN 'friend' ELSE 'asked' END AS kind, created_at
        FROM friends WHERE asked_by = ${account} AND state <> 'dropped'
        UNION ALL
        SELECT id, asked_by, CASE state WHEN 'friends' THEN 'friend' ELSE 'asking' END, created_at
        FROM friends WHERE asked = ${account} AND state IN ('asked', 'friends')
        UNION ALL
        SELECT id, blocked, 'blocked', created_at FROM blocks WHERE account = ${account}
      )
      SELECT ties.id, other AS account, save->>'name' AS name, save->'look' AS look, kind
      FROM ties JOIN accounts ON accounts.id = other
      ORDER BY ties.created_at`;
    return rows.map(({ id, account, name, look, kind }) => ({
      id,
      account,
      name: cleanText(name ?? '', MAX_NAME_LENGTH) || NAMELESS,
      look: parseSavedLook(look),
      kind,
    }));
  }

  /**
   * Asks someone, or says yes if they had asked. `heard` is whether they get to know. If they are `unwanted`, it only
   * looks as if they had asked. If whom they ask is `closed`, they can't, whether they are unwanted or not.
   */
  async ask(
    from: string,
    to: string,
    { unwanted = false, closed = false } = {},
  ): Promise<{ result: AskResult; heard: boolean }> {
    if (await this.isBlocked(from, to)) return { result: 'blocked', heard: false };
    const state: State = unwanted || (await this.isBlocked(to, from)) ? 'declined' : 'asked';
    const sql = await this.database.get();
    const [theirs] = await sql`
      UPDATE friends SET state = 'friends'
      WHERE asked_by = ${to} AND asked = ${from} AND state IN ('asked', 'declined')
      RETURNING id`;
    if (theirs) return { result: 'friends', heard: true };
    if (closed) return { result: 'closed', heard: false };
    const [{ count }]: [{ count: number }] = await sql`
      SELECT count(*)::integer AS count FROM friends
      WHERE (asked_by = ${from} AND state <> 'dropped') OR (asked = ${from} AND state = 'friends')`;
    if (count >= MOST_FRIENDS) return { result: 'full', heard: false };
    const [made] = await sql`
      INSERT INTO friends (asked_by, asked, state) VALUES (${from}, ${to}, ${state}) ON CONFLICT DO NOTHING RETURNING id`;
    if (made) return { result: 'asked', heard: state === 'asked' };
    // Taken back after a no. It's still a no if the same one asks again
    const [again]: { state: State }[] = await sql`
      UPDATE friends SET asked_by = ${from}, asked = ${to}, created_at = now(),
        state = CASE WHEN asked_by = ${from} THEN 'declined' ELSE ${state} END
      WHERE state = 'dropped' AND ${from} IN (asked_by, asked) AND ${to} IN (asked_by, asked)
      RETURNING state`;
    if (again) return { result: 'asked', heard: again.state === 'asked' };
    return { result: 'already', heard: false };
  }

  /** Says yes to someone. Whose account that is, or null if they don't ask anymore. */
  async accept(account: string, id: string): Promise<string | null> {
    const sql = await this.database.get();
    const [row]: { asked_by: string }[] = await sql`
      UPDATE friends SET state = 'friends' WHERE id = ${id} AND asked = ${account} AND state = 'asked'
      RETURNING asked_by`;
    return row?.asked_by ?? null;
  }

  /** Says no, takes asking back, or ends it. Whose account the other is, or null if that would tell them about a no. */
  async drop(account: string, id: string): Promise<string | null> {
    const sql = await this.database.get();
    const [silent] = await sql`
      UPDATE friends SET state = CASE state WHEN 'asked' THEN 'declined' ELSE 'dropped' END
      WHERE id = ${id} AND ((asked = ${account} AND state = 'asked') OR (asked_by = ${account} AND state = 'declined'))
      RETURNING id`;
    if (silent) return null;
    const [row]: { other: string }[] = await sql`
      DELETE FROM friends
      WHERE id = ${id} AND ((asked_by = ${account} AND state IN ('asked', 'friends')) OR (asked = ${account} AND state = 'friends'))
      RETURNING CASE WHEN asked_by = ${account} THEN asked ELSE asked_by END AS other`;
    return row?.other ?? null;
  }

  async isBlocked(account: string, other: string) {
    const sql = await this.database.get();
    const [row] = await sql`SELECT id FROM blocks WHERE account = ${account} AND blocked = ${other}`;
    return row !== undefined;
  }

  /** The accounts of everyone who has blocked someone. */
  async blockersOf(account: string) {
    const sql = await this.database.get();
    const rows: { account: string }[] = await sql`SELECT account FROM blocks WHERE blocked = ${account}`;
    return rows.map((row) => row.account);
  }

  /** From now on they have nothing to do with each other. */
  async block(account: string, other: string) {
    const sql = await this.database.get();
    await sql.begin(async (step) => {
      await step`INSERT INTO blocks (account, blocked) VALUES (${account}, ${other}) ON CONFLICT DO NOTHING`;
      await step`
        UPDATE friends SET state = 'declined' WHERE asked_by = ${other} AND asked = ${account} AND state = 'asked'`;
      await step`
        DELETE FROM friends
        WHERE (asked_by = ${account} AND asked = ${other})
          OR (asked_by = ${other} AND asked = ${account} AND state = 'friends')`;
    });
  }

  /** Whose account that was, or null if there was no such block. */
  async unblock(account: string, id: string): Promise<string | null> {
    const sql = await this.database.get();
    const [row]: { blocked: string }[] = await sql`
      DELETE FROM blocks WHERE id = ${id} AND account = ${account} RETURNING blocked`;
    return row?.blocked ?? null;
  }

  /** The accounts of everyone whose voice someone doesn't want to hear. */
  async mutedBy(account: string) {
    const sql = await this.database.get();
    const rows: { muted: string }[] = await sql`SELECT muted FROM mutes WHERE account = ${account}`;
    return rows.map((row) => row.muted);
  }

  async setMuted(account: string, other: string, on: boolean) {
    const sql = await this.database.get();
    if (on) await sql`INSERT INTO mutes (account, muted) VALUES (${account}, ${other}) ON CONFLICT DO NOTHING`;
    else await sql`DELETE FROM mutes WHERE account = ${account} AND muted = ${other}`;
  }

  async privacyOf(account: string) {
    const sql = await this.database.get();
    const [row]: { privacy: unknown }[] = await sql`SELECT privacy FROM accounts WHERE id = ${account}`;
    return parsePrivacy(row?.privacy);
  }

  /** Gives back all of it. */
  async changePrivacy(account: string, changes: Partial<Privacy>) {
    const sql = await this.database.get();
    const [row]: { privacy: unknown }[] = await sql`
      UPDATE accounts SET privacy = privacy || ${JSON.stringify(changes)}::text::jsonb
      WHERE id = ${account} RETURNING privacy`;
    return parsePrivacy(row?.privacy);
  }

  /** What someone is called, for those who hear from them. */
  async nameOf(account: string) {
    const sql = await this.database.get();
    const [row]: { name: string | null }[] =
      await sql`SELECT save->>'name' AS name FROM accounts WHERE id = ${account}`;
    return cleanText(row?.name ?? '', MAX_NAME_LENGTH) || NAMELESS;
  }
}
