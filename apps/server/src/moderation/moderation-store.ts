import {
  cleanText,
  isBan,
  MAX_NAME_LENGTH,
  parseSavedLook,
  STAFF_ACTIONS,
  type Because,
  type CampEdit,
  type Look,
  type Measure,
  type MeasureTaken,
  type Reason,
  type Report,
  type StaffAction,
  type StaffEvent,
  type StaffHistoryAnswer,
  type StaffKind,
} from '@campfire/shared';

import type { Ids } from '../accounts/accounts';
import { holdIds, wholeIds } from '../accounts/ids';
import { AT_IT } from '../camps/camp-history';
import type { Database } from '../database';
import { REMEMBERED } from '../recorder/voices';

/** Whom something is about, whether they still play or not. Guests are only known by their browser. */
export interface Whom extends Ids {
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
  /** What they tried to write, if that's what it's for by itself. */
  tried?: string | null;
}

/** What someone who looks after the game did, besides measures and reports. */
export interface Deed {
  action: Exclude<StaffAction, 'measure' | 'lift' | 'report'>;
  by: { account: string; name: string };
  whom?: { name: string; look: Look | null } | null;
  /** What was announced. */
  note?: string;
  /** Where. */
  camp?: string | null;
  edits?: CampEdit[];
}

interface HappenedRow {
  key: string;
  action: StaffAction;
  /** To the microsecond, for the next ones to go on from there. */
  exact: string;
  at: Date;
  taken_by: string;
  measure: Measure | null;
  until: Date | null;
  name: string | null;
  look: unknown;
  is_guest: boolean;
  reason: Reason | null;
  note: string;
  camp: string | null;
  edits: CampEdit[] | null;
}

interface WhomRow {
  discord_id: string | null;
  steam_id: string | null;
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
  tried: string | null;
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
/** How much of the history is read at once. */
const PAGE = 50;
/** How long everything is kept after it's over, in days. */
const KEPT_DAYS = 365;
/** The same for what someone said, if nobody gets to the report about it. The website says so. */
const SOUND_DAYS = 14;
/** How long to wait for what someone says after a report, in ms, with some time to save it. */
const SOUND_COMES = REMEMBERED + 10_000;

/** Guests have nothing but their browser. */
export const isGuest = ({ discordId, steamId }: Ids) => discordId === null && steamId === null;

const whomOf = ({ discord_id, steam_id, browser, name, look }: WhomRow): Whom => ({
  discordId: discord_id,
  steamId: steam_id,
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
  tried: row.tried,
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
    await sql`DELETE FROM staff_actions WHERE created_at < now() - make_interval(days => ${KEPT_DAYS})`;
  }

  /** The bans that are on. A server from before Steam only wrote down Discord, so whoever has connected both gets the other ID first. */
  async bans(): Promise<Taken[]> {
    const sql = await this.database.get();
    const rows = await sql.begin(async (step): Promise<MeasureRow[]> => {
      await holdIds(step);
      await step`
        UPDATE measures
        SET discord_id = coalesce(measures.discord_id, accounts.discord_id), steam_id = coalesce(measures.steam_id, accounts.steam_id)
        FROM accounts
        WHERE (measures.discord_id IS NULL OR measures.steam_id IS NULL) AND measures.lifted_at IS NULL
          AND (measures.discord_id = accounts.discord_id OR measures.steam_id = accounts.steam_id)`;
      return step`
        SELECT * FROM measures
        WHERE measure IN ('chat', 'voice', 'game') AND lifted_at IS NULL AND (until IS NULL OR until > now())`;
    });
    return rows.map(takenOf);
  }

  /** Says whom it's about in the end: they may have connected the other one of Discord and Steam just now. */
  async add(taken: Taken): Promise<Ids> {
    const { id, measure, browser, name, look, reason, note, by, at, until, tried = null } = taken;
    const sql = await this.database.get();
    return sql.begin(async (step) => {
      await holdIds(step);
      const ids = await wholeIds(step, taken);
      await step`
        INSERT INTO measures (id, measure, discord_id, steam_id, browser, name, look, reason, note, taken_by, created_at, until, tried)
        VALUES (${id}, ${measure}, ${ids.discordId}, ${ids.steamId}, ${browser}, ${name}, ${JSON.stringify(look)}::text::jsonb,
          ${reason}, ${note}, ${by}, ${at}, ${until}, ${tried})`;
      return ids;
    });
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
      const taken = takenOf(row);
      const { id, measure, name, look, reason, note, by, at, until } = taken;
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
        isGuest: isGuest(taken),
        liftedBy: row.lifted_by,
        isOn: isBan(measure) && row.is_on,
        tried: row.tried,
      };
    });
  }

  async addReport(whom: Whom, { reason, note }: Because, by: string, camp: string, lines: string[]) {
    const { browser, name, look } = whom;
    const sql = await this.database.get();
    const id = Bun.randomUUIDv7();
    await sql.begin(async (step) => {
      await holdIds(step);
      const { discordId, steamId } = await wholeIds(step, whom);
      await step`
        INSERT INTO reports (id, discord_id, steam_id, browser, name, look, reason, note, reported_by, camp, lines)
        VALUES (${id}, ${discordId}, ${steamId}, ${browser}, ${name}, ${JSON.stringify(look)}::text::jsonb, ${reason}, ${note},
          ${by}, ${camp}, ${JSON.stringify(lines)}::text::jsonb)`;
    });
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
        WHERE measures.discord_id = reports.discord_id OR measures.steam_id = reports.steam_id OR measures.browser = reports.browser
      ) AS before, EXISTS (SELECT 1 FROM report_sounds WHERE report = reports.id) AS has_sound
      FROM reports WHERE handled_at IS NULL ORDER BY created_at LIMIT ${LISTED}`;
    return rows.map((row) => {
      const whom = whomOf(row);
      return {
        id: row.id,
        name: whom.name,
        look: whom.look,
        isGuest: isGuest(whom),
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

  async addDeed({ action, by, whom = null, note = '', camp = null, edits = [] }: Deed) {
    const sql = await this.database.get();
    if (action === 'edit' && (await this.goesOn(by.account, edits))) return;
    await sql`
      INSERT INTO staff_actions (id, action, by_account, taken_by, name, look, note, camp, edits)
      VALUES (${Bun.randomUUIDv7()}, ${action}, ${by.account}, ${by.name}, ${whom?.name ?? null},
        ${JSON.stringify(whom?.look ?? null)}::text::jsonb, ${note}, ${camp}, ${JSON.stringify(edits)}::text::jsonb)`;
  }

  /** Whether someone only went on with the change they made last. */
  private async goesOn(account: string, edits: CampEdit[]) {
    const sql = await this.database.get();
    const [last]: unknown[] = await sql`
      UPDATE staff_actions SET edits = edits || ${JSON.stringify(edits)}::text::jsonb
      WHERE id = (SELECT id FROM staff_actions WHERE by_account = ${account} ORDER BY created_at DESC, id DESC LIMIT 1)
        AND action = 'edit' AND jsonb_array_length(edits) < ${AT_IT.most}
        AND created_at > now() - make_interval(secs => ${AT_IT.seconds})
      RETURNING 1`;
    return last !== undefined;
  }

  /**
   * Everything that those who look after the game did, the last things first: measures and when they ended early,
   * reports that were dealt with, and the rest. Only of one kind, and with a name in it, if that's asked for. `before` is
   * where the last answer ended.
   */
  async history(kind: StaffKind | null, search: string, before: string | null): Promise<StaffHistoryAnswer> {
    const sql = await this.database.get();
    const actions = JSON.stringify(kind ? STAFF_ACTIONS[kind] : Object.values(STAFF_ACTIONS).flat());
    const [at, key] = before?.split(' ') ?? [null, null];
    const rows: HappenedRow[] = await sql`
      WITH happened AS (
        SELECT id::text AS key, 'measure' AS action, created_at AS at, taken_by, measure, until, name, look,
          discord_id IS NULL AND steam_id IS NULL AS is_guest, reason, note, NULL AS camp, NULL::jsonb AS edits
        FROM measures
        UNION ALL
        SELECT id || '-lift', 'lift', lifted_at, lifted_by, measure, until, name, look, discord_id IS NULL AND steam_id IS NULL,
          reason, note, NULL, NULL
        FROM measures WHERE lifted_at IS NOT NULL
        UNION ALL
        SELECT id::text, 'report', handled_at, handled_by, NULL, NULL, name, look, discord_id IS NULL AND steam_id IS NULL,
          reason, note, camp, NULL
        FROM reports WHERE handled_at IS NOT NULL
        UNION ALL
        SELECT id::text, action, created_at, taken_by, NULL, NULL, name, look, false, NULL, note, camp, edits
        FROM staff_actions
      )
      SELECT *, to_char(at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS exact FROM happened
      WHERE ${actions}::text::jsonb ? action
        AND (${search} = '' OR position(lower(${search}) IN lower(taken_by)) > 0
          OR position(lower(${search}) IN lower(coalesce(name, ''))) > 0)
        AND (${at}::timestamptz IS NULL OR (at, key) < (${at}::timestamptz, ${key}::text))
      ORDER BY at DESC, key DESC LIMIT ${PAGE + 1}`;
    const listed = rows.slice(0, PAGE);
    const last = listed.at(-1);
    return {
      events: listed.map((row): StaffEvent => ({
        id: row.key,
        at: row.at.getTime(),
        action: row.action,
        by: row.taken_by,
        measure: row.measure,
        until: row.until?.getTime() ?? null,
        whom: row.name === null ? null : { name: row.name, look: parseSavedLook(row.look), isGuest: row.is_guest },
        reason: row.reason,
        note: row.note,
        camp: row.camp,
        edits: row.edits ?? [],
      })),
      next: last && rows.length > PAGE ? `${last.exact} ${last.key}` : null,
    };
  }

  async isGameModerator({ discordId, steamId }: Ids) {
    const sql = await this.database.get();
    const [row]: unknown[] = await sql`
      SELECT 1 FROM accounts WHERE (discord_id = ${discordId} OR steam_id = ${steamId}) AND is_moderator`;
    return row !== undefined;
  }

  /** Since when some have their accounts, in ms. */
  async sinceWhen(accounts: string[]): Promise<Map<string, number>> {
    const sql = await this.database.get();
    const rows: { id: string; created_at: Date }[] = await sql`
      SELECT id, created_at FROM accounts
      WHERE id IN (SELECT value::uuid FROM jsonb_array_elements_text(${JSON.stringify(accounts)}::text::jsonb))`;
    return new Map(rows.map(({ id, created_at }) => [id, created_at.getTime()]));
  }

  async gameModerators() {
    const sql = await this.database.get();
    const rows: { id: string; name: string | null; look: unknown }[] = await sql`
      SELECT id, save->>'name' AS name, save->'look' AS look FROM accounts WHERE is_moderator ORDER BY created_at`;
    return rows.map(({ id, name, look }) => ({ id, name: cleanName(name), look: parseSavedLook(look) }));
  }

  /** Whether that changed anything. */
  async setGameModerator(account: string, on: boolean) {
    const sql = await this.database.get();
    const changed: unknown[] = await sql`
      UPDATE accounts SET is_moderator = ${on} WHERE id = ${account} AND is_moderator <> ${on} RETURNING id`;
    return changed.length > 0;
  }

  /** What someone is called and looks like. */
  async whoIs(account: string) {
    const sql = await this.database.get();
    const [row]: { name: string | null; look: unknown }[] = await sql`
      SELECT save->>'name' AS name, save->'look' AS look FROM accounts WHERE id = ${account}`;
    return { name: cleanName(row?.name), look: parseSavedLook(row?.look) };
  }

  async idsOf(account: string): Promise<Ids> {
    const sql = await this.database.get();
    const [row]: { discord_id: string | null; steam_id: string | null }[] =
      await sql`SELECT discord_id, steam_id FROM accounts WHERE id = ${account}`;
    return { discordId: row?.discord_id ?? null, steamId: row?.steam_id ?? null };
  }

  async nameOf(account: string) {
    const sql = await this.database.get();
    const [row]: { name: string | null }[] =
      await sql`SELECT save->>'name' AS name FROM accounts WHERE id = ${account}`;
    return cleanName(row?.name);
  }
}

const cleanName = (name: string | null | undefined) => cleanText(name ?? '', MAX_NAME_LENGTH) || 'Someone';
