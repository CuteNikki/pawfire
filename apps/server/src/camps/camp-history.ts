import {
  joinEdits,
  parseSavedLook,
  type CampAction,
  type CampEdit,
  type CampEvent,
  type CampHistoryAnswer,
  type Look,
} from '@campfire/shared';

import type { Database } from '../database';
import { nameIn } from './camp-store';

/** Whom something was done about: by their account, or as a guest by what they were called. */
export interface About {
  account: string | null;
  name: string;
  look: Look | null;
}
export interface Happened {
  action: CampAction;
  /** The account of who did it. */
  by: string;
  about?: About;
  edits?: CampEdit[];
}

/** For how long it's kept, in days. The website says so. */
const KEPT_DAYS = 90;
/** How many are read at once. */
const PAGE = 50;
/** Whoever changes more within so many seconds is still at it, so it stays one change. */
export const STILL_AT_IT = 120;

interface Row {
  id: string;
  action: CampAction;
  by_name: string | null;
  by_look: unknown;
  by_account: string | null;
  account: string | null;
  name: string | null;
  look: unknown;
  guest_name: string | null;
  guest_look: unknown;
  edits: CampEdit[];
  created_at: Date;
}

function read(row: Row): CampEvent {
  const isGuest = row.guest_name !== null;
  const whom = {
    name: nameIn(isGuest ? row.guest_name : row.name),
    look: parseSavedLook(isGuest ? row.guest_look : row.look),
    isGuest,
  };
  return {
    id: row.id,
    at: row.created_at.getTime(),
    action: row.action,
    by: { name: nameIn(row.by_name), look: parseSavedLook(row.by_look) },
    whom: row.action === 'edit' ? null : whom,
    edits: row.edits,
  };
}

/** What was done and changed at camps, in the database. */
export class CampHistory {
  /** One after the other, as the next change may belong to the last one. */
  private line: Promise<unknown> = Promise.resolve();

  constructor(private database: Database) {}

  /** Never keeps anyone waiting: whatever happened did so, whether it can be written down or not. */
  add(camp: string, happened: Happened) {
    this.line = this.line
      .then(() => this.write(camp, happened))
      .catch((error: unknown) => console.error('Writing down what happened at a camp:', error));
    return this.line;
  }

  private async write(camp: string, { action, by, about, edits = [] }: Happened) {
    const sql = await this.database.get();
    if (action === 'edit' && (await this.goesOn(camp, by, edits))) return;
    const guest = about?.account === null ? about : null;
    await sql`
      INSERT INTO camp_history (id, camp, action, by_account, account, guest_name, guest_look, edits)
      VALUES (${Bun.randomUUIDv7()}, ${camp}, ${action}, ${by}, ${about?.account ?? null}, ${guest?.name ?? null},
        ${JSON.stringify(guest?.look ?? null)}::text::jsonb, ${JSON.stringify(edits)}::text::jsonb)`;
  }

  /** Whether it was part of the last change. Nothing is left of one that was taken back. */
  private async goesOn(camp: string, by: string, edits: CampEdit[]) {
    const sql = await this.database.get();
    const [last]: { id: string; action: CampAction; by_account: string | null; edits: CampEdit[]; is_new: boolean }[] =
      await sql`
        SELECT id, action, by_account, edits, created_at > now() - make_interval(secs => ${STILL_AT_IT}) AS is_new
        FROM camp_history WHERE camp = ${camp} ORDER BY id DESC LIMIT 1`;
    if (!last?.is_new || last.action !== 'edit' || last.by_account !== by) return false;
    const joined = joinEdits(last.edits, edits);
    if (joined.length)
      await sql`UPDATE camp_history SET edits = ${JSON.stringify(joined)}::text::jsonb WHERE id = ${last.id}`;
    else await sql`DELETE FROM camp_history WHERE id = ${last.id}`;
    return true;
  }

  /** What happened last, or before something else. */
  async list(camp: string, before: string | null): Promise<CampHistoryAnswer> {
    // With what has just happened
    await this.line;
    const sql = await this.database.get();
    const rows: Row[] = await sql`
      SELECT camp_history.*, them.save->>'name' AS by_name, them.save->'look' AS by_look,
        whom.save->>'name' AS name, whom.save->'look' AS look
      FROM camp_history
      LEFT JOIN accounts them ON them.id = by_account
      LEFT JOIN accounts whom ON whom.id = account
      WHERE camp = ${camp} AND (${before}::uuid IS NULL OR camp_history.id < ${before}::uuid)
      ORDER BY camp_history.id DESC LIMIT ${PAGE + 1}`;
    return { events: rows.slice(0, PAGE).map(read), more: rows.length > PAGE };
  }

  /** Forgets what is too long ago. */
  async clean() {
    const sql = await this.database.get();
    await sql`DELETE FROM camp_history WHERE created_at < now() - make_interval(days => ${KEPT_DAYS})`;
  }
}
