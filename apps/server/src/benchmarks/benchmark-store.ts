import type { Database } from '../database';

/** For how long they stay, and how many of them at most. */
const KEPT_DAYS = 90;
const MOST = 200;
/** How much of each the list has, which is what it's about, in characters. */
const START = 1500;

/** Nobody's name is in there, or who has sent it. */
export interface SharedBenchmark {
  id: string;
  /** In ms. */
  at: number;
  start: string;
}

/** What the game's benchmark found on the devices of those who have shared it, in the database. */
export class BenchmarkStore {
  constructor(private database: Database) {}

  async clean() {
    const sql = await this.database.get();
    await sql`
      DELETE FROM benchmarks
      WHERE created_at < now() - make_interval(days => ${KEPT_DAYS})
        OR id IN (SELECT id FROM benchmarks ORDER BY created_at DESC, id DESC OFFSET ${MOST})`;
  }

  async add(report: string) {
    const sql = await this.database.get();
    await sql`INSERT INTO benchmarks (id, report) VALUES (${Bun.randomUUIDv7()}, ${report})`;
    await this.clean();
  }

  /** The newest first. */
  async list(): Promise<SharedBenchmark[]> {
    const sql = await this.database.get();
    const rows: { id: string; start: string; created_at: Date }[] = await sql`
      SELECT id, left(report, ${START}) AS start, created_at FROM benchmarks ORDER BY created_at DESC, id DESC LIMIT ${MOST}`;
    return rows.map(({ id, start, created_at }) => ({ id, at: created_at.getTime(), start }));
  }

  async read(id: string): Promise<string | null> {
    const sql = await this.database.get();
    const [row]: { report: string }[] = await sql`SELECT report FROM benchmarks WHERE id = ${id}`;
    return row?.report ?? null;
  }

  async drop(id: string) {
    const sql = await this.database.get();
    await sql`DELETE FROM benchmarks WHERE id = ${id}`;
  }
}
