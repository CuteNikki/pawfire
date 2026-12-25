import { SQL } from 'bun';
import { readdir } from 'node:fs/promises';

const MIGRATIONS = new URL('../../migrations/', import.meta.url).pathname;
/** Any number, as long as every server takes the same: only one of them changes the tables at a time. */
const MIGRATING = 7_291_533;

async function migrate(sql: SQL) {
  const files = (await readdir(MIGRATIONS)).filter((file) => file.endsWith('.sql')).toSorted();
  await sql.begin(async (step) => {
    await step`SELECT pg_advisory_xact_lock(${MIGRATING})`;
    await step`CREATE TABLE IF NOT EXISTS migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())`;
    const applied: { name: string }[] = await step`SELECT name FROM migrations`;
    for (const name of files) {
      if (applied.some((one) => one.name === name)) continue;
      await step.unsafe(await Bun.file(MIGRATIONS + name).text());
      await step`INSERT INTO migrations (name) VALUES (${name})`;
      console.log(`Applied ${name}`);
    }
  });
}

/**
 * The game never waits for the database: it's only asked once someone needs it, and again the next time when it wasn't there.
 */
export function openDatabase(url: string) {
  const sql = new SQL(url, { max: 5, connectionTimeout: 5, idleTimeout: 60 });
  let ready: Promise<void> | null = null;
  return {
    /** With its tables up to date. */
    async get() {
      ready ??= migrate(sql).catch((error: unknown) => {
        ready = null;
        throw error;
      });
      await ready;
      return sql;
    },
    close: () => sql.close(),
  };
}
export type Database = ReturnType<typeof openDatabase>;
