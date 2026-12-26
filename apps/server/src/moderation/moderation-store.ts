import {
  cleanText,
  isBan,
  MAX_NAME_LENGTH,
  parseSavedLook,
  type Because,
  type Look,
  type Measure,
  type MeasureTaken,
  type Reason,
  type Report,
} from '@campfire/shared';

import type { Database } from '../database';
import { REMEMBERED } from '../recorder/voices';

/** Whom something is about, whether they still play or not. Guests are only known by their browser. */
export interface Whom {
  discordId: string | null;
  browser: string | null;
  name: string;
  look: Look | null;
}

/** Something that was done about someone, as it's kept. */
export interface Taken extends Whom, Because {
  id: string;
  measure: Measure;
  by: string;
  at: Date;
  /** Null if it's for good. */
  until: Date | null;
}

interface WhomRow {
  discord_id: string | null;
  browser: string | null;
  name: string;
  look: unknown;
}
interface MeasureRow extends WhomRow {
  id: string;
  measure: Measure;
  reason: Reason;
  note: string;
  taken_by: string;
  lifted_by: string | null;
  created_at: Date;
  until: Date | null;
  is_on: boolean;
}
interface ReportRow extends WhomRow {
  id: string;
  reason: Reason;
  note: string;
  reported_by: string;
  camp: string;
  lines: string[];
  created_at: Date;
  before: number;
  has_sound: boolean;
}

/** How many of what was done are listed, besides the bans that are still on. */
const LISTED = 100;
/** How long everything is kept after it's over, in days. */
const KEPT_DAYS = 365;
/** The same for what someone said, if nobody gets to the report about it. Players agree to that when they are asked. */
const SOUND_DAYS = 14;
/** How long to wait for what someone says after a report, in ms, with some time to save it. */
const SOUND_COMES = REMEMBERED + 10_000;

const whomOf = ({ discord_id, browser, name, look }: WhomRow): Whom => ({
  discordId: discord_id,
  browser,
  name,
  look: parseSavedLook(look),
});
const takenOf = (row: MeasureRow): Taken => ({
  ...whomOf(row),
  id: row.id,
  measure: row.measure,
  reason: row.reason,
  note: row.note,
  by: row.taken_by,
  at: row.created_at,
  until: row.until,
});

function soundOf({ reason, has_sound, created_at }: ReportRow): Report['sound'] {
  if (reason !== 'voice') return null;
  if (has_sound) return 'there';
  return Date.now() - created_at.getTime() < SOUND_COMES ? 'soon' : 'nothing';
}

/** What was done and reported, in the database. */
export class ModerationStore {
  constructor(private database: Database) {}

  /** Deletes what's long over. */
  async clean() {
    const sql = await this.database.get();
    await sql`
      DELETE FROM measures
      WHERE coalesce(lifted_at, until, CASE WHEN measure IN ('warn', 'kick') THEN created_at END)
        < now() - make_interval(days => ${KEPT_DAYS})`;
    await sql`DELETE FROM report_sounds WHERE created_at < now() - make_interval(days => ${SOUND_DAYS})`;
    await sql`DELETE FROM reports WHERE created_at < now() - make_interval(days => ${KEPT_DAYS})`;
  }

  /** The bans that are on. */
  async bans(): Promise<Taken[]> {
    const sql = await this.database.get();
    const rows: MeasureRow[] = await sql`
      SELECT * FROM measures
      WHERE measure IN ('chat', 'voice', 'game') AND lifted_at IS NULL AND (until IS NULL OR until > now())`;
    return rows.map(takenOf);
  }

  async add({ id, measure, discordId, browser, name, look, reason, note, by, at, until }: Taken) {
    const sql = await this.database.get();
    await sql`
      INSERT INTO measures (id, measure, discord_id, browser, name, look, reason, note, taken_by, created_at, until)
      VALUES (${id}, ${measure}, ${discordId}, ${browser}, ${name}, ${JSON.stringify(look)}::text::jsonb, ${reason}, ${note},
        ${by}, ${at}, ${until})`;
  }

  async lift(id: string, by: string) {
    const sql = await this.database.get();
    await sql`UPDATE measures SET lifted_by = ${by}, lifted_at = now() WHERE id = ${id} AND lifted_at IS NULL`;
  }

  async measures(): Promise<MeasureTaken[]> {
    const sql = await this.database.get();
    const rows: MeasureRow[] = await sql`
      WITH listed AS (
        SELECT *, measure IN ('chat', 'voice', 'game') AND lifted_at IS NULL AND (until IS NULL OR until > now()) AS is_on,
          row_number() OVER (ORDER BY created_at DESC) AS place
        FROM measures
      )
      SELECT * FROM listed WHERE is_on OR place <= ${LISTED} ORDER BY created_at DESC`;
    return rows.map((row) => {
      const { id, measure, name, look, reason, note, by, at, until, discordId } = takenOf(row);
      return {
        id,
        measure,
        name,
        look,
        reason,
        note,
        by,
        at: at.getTime(),
        until: until?.getTime() ?? null,
        isGuest: discordId === null,
        liftedBy: row.lifted_by,
        isOn: isBan(measure) && row.is_on,
      };
    });
  }

  async addReport(
    { discordId, browser, name, look }: Whom,
    { reason, note }: Because,
    by: string,
    camp: string,
    lines: string[],
  ) {
    const sql = await this.database.get();
    const id = Bun.randomUUIDv7();
    await sql`
      INSERT INTO reports (id, discord_id, browser, name, look, reason, note, reported_by, camp, lines)
      VALUES (${id}, ${discordId}, ${browser}, ${name}, ${JSON.stringify(look)}::text::jsonb, ${reason}, ${note}, ${by},
        ${camp}, ${JSON.stringify(lines)}::text::jsonb)`;
    return id;
  }

  /** Keeps what someone said with the report about it, unless that's been dealt with meanwhile. */
  async addSound(report: string, sound: Uint8Array) {
    const sql = await this.database.get();
    await sql`
      INSERT INTO report_sounds (report, sound)
      SELECT id, ${sound} FROM reports WHERE id = ${report} AND handled_at IS NULL FOR UPDATE`;
  }

  async soundOf(report: string): Promise<Uint8Array<ArrayBuffer> | null> {
    const sql = await this.database.get();
    const [row]: { sound: Uint8Array<ArrayBuffer> }[] =
      await sql`SELECT sound FROM report_sounds WHERE report = ${report}`;
    return row?.sound ?? null;
  }

  async countReports(): Promise<number> {
    const sql = await this.database.get();
    const [row]: { count: number }[] =
      await sql`SELECT count(*)::integer AS count FROM reports WHERE handled_at IS NULL`;
    return row?.count ?? 0;
  }

  /** Those nobody has looked at, the oldest first, with whom they are about. */
  async reports(): Promise<(Omit<Report, 'player'> & { whom: Whom })[]> {
    const sql = await this.database.get();
    const rows: ReportRow[] = await sql`
      SELECT *, (
        SELECT count(*)::integer FROM measures
        WHERE measures.discord_id = reports.discord_id OR measures.browser = reports.browser
      ) AS before, EXISTS (SELECT 1 FROM report_sounds WHERE report = reports.id) AS has_sound
      FROM reports WHERE handled_at IS NULL ORDER BY created_at LIMIT ${LISTED}`;
    return rows.map((row) => {
      const whom = whomOf(row);
      return {
        id: row.id,
        name: whom.name,
        look: whom.look,
        isGuest: whom.discordId === null,
        whom,
        reason: row.reason,
        note: row.note,
        by: row.reported_by,
        at: row.created_at.getTime(),
        camp: row.camp,
        lines: row.lines,
        before: row.before,
        sound: soundOf(row),
      };
    });
  }

  /** Whom an open report is about, and why. */
  async reported(id: string): Promise<{ whom: Whom; reason: Reason } | null> {
    const sql = await this.database.get();
    const [row]: ReportRow[] = await sql`SELECT * FROM reports WHERE id = ${id} AND handled_at IS NULL`;
    return row ? { whom: whomOf(row), reason: row.reason } : null;
  }

  async handle(id: string, by: string) {
    const sql = await this.database.get();
    await sql.begin(async (step) => {
      await step`UPDATE reports SET handled_by = ${by}, handled_at = now() WHERE id = ${id} AND handled_at IS NULL`;
      await step`DELETE FROM report_sounds WHERE report = ${id}`;
    });
  }

  async isModerator(discordId: string) {
    const sql = await this.database.get();
    const [row]: unknown[] = await sql`SELECT 1 FROM accounts WHERE discord_id = ${discordId} AND is_moderator`;
    return row !== undefined;
  }

  async moderators() {
    const sql = await this.database.get();
    const rows: { id: string; name: string | null; look: unknown }[] = await sql`
      SELECT id, save->>'name' AS name, save->'look' AS look FROM accounts WHERE is_moderator ORDER BY created_at`;
    return rows.map(({ id, name, look }) => ({ id, name: cleanName(name), look: parseSavedLook(look) }));
  }

  async setModerator(account: string, on: boolean) {
    const sql = await this.database.get();
    await sql`UPDATE accounts SET is_moderator = ${on} WHERE id = ${account}`;
  }

  async nameOf(account: string) {
    const sql = await this.database.get();
    const [row]: { name: string | null }[] =
      await sql`SELECT save->>'name' AS name FROM accounts WHERE id = ${account}`;
    return cleanName(row?.name);
  }
}

const cleanName = (name: string | null | undefined) => cleanText(name ?? '', MAX_NAME_LENGTH) || 'Someone';
