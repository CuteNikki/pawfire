import type { Camp, CampState } from './camp';
import type { Database } from './database';

/** After how long it tries again when the database wasn't there, in ms. */
const RETRY = 10_000;

/**
 * Remembers a camp in the database, for it to be the same after a restart. The camp never waits for that: it opens as a
 * new one, and becomes what it was once the database answers.
 */
export class CampKeeper {
  private known: CampState;
  private loaded = false;
  private busy = false;
  private nextTry = 0;

  constructor(
    private camp: Camp,
    private database: Database,
    private name: string,
  ) {
    this.known = camp.state;
  }

  /** Saves the camp if anything about it has changed. For calling again and again. */
  async update() {
    if (this.busy || performance.now() < this.nextTry) return;
    this.busy = true;
    try {
      if (!this.loaded) await this.load();
      if (!this.isKnown) await this.save();
    } catch (error) {
      this.nextTry = performance.now() + RETRY;
      console.error('The camp could not be remembered:', error instanceof Error ? error.message : error);
    } finally {
      this.busy = false;
    }
  }

  /** Its parts are never changed, only replaced. */
  private get isKnown() {
    const { state } = this.camp;
    return (Object.keys(state) as (keyof CampState)[]).every((key) => state[key] === this.known[key]);
  }

  private async load() {
    const sql = await this.database.get();
    // Only this server writes it. What an older one didn't know about yet is missing.
    const [row]: { state: Partial<CampState> }[] = await sql`SELECT state FROM camps WHERE name = ${this.name}`;
    this.loaded = true;
    // Whoever has changed it in the meantime wants it that way
    if (!row || !this.isKnown) return;
    this.camp.restore(row.state);
    this.known = this.camp.state;
  }

  private async save() {
    const sql = await this.database.get();
    const { state } = this.camp;
    await sql`
      INSERT INTO camps (name, state) VALUES (${this.name}, ${this.camp.saved()})
      ON CONFLICT (name) DO UPDATE SET state = excluded.state, saved_at = now()`;
    this.known = state;
  }
}
