import {
  cleanText,
  CLOSE_BLOCKED,
  CLOSE_KICKED,
  MAX_NAME_LENGTH,
  parseSavedLook,
  type KeptOut,
  type SendOutResult,
} from '@campfire/shared';

import type { Camp } from '../camps/camp';
import type { Database } from '../database';
import { PassingBlocks, type Traces } from '../friends/passing-blocks';
import type { Moderation, Person } from './moderation';

/** Whom owners don't want at their camp, without having blocked them. Guests stay out for a day. */
export class Doors {
  /** Guests, and those with an account who could come back as one, by the owner's account. */
  private passing: PassingBlocks;

  constructor(
    private database: Database,
    private moderation: Moderation,
    now: () => number = () => performance.now(),
  ) {
    this.passing = new PassingBlocks(now);
  }

  /** Whether someone can't come to a camp. */
  async isShut({ ownedBy }: Camp, who: Person) {
    if (ownedBy === null) return false;
    const traces: Traces = { ...who, account: who.visitor?.id ?? null };
    if (traces.account !== null) {
      const sql = await this.database.get();
      const [row]: unknown[] =
        await sql`SELECT 1 FROM kept_out WHERE owner = ${ownedBy} AND account = ${traces.account}`;
      if (row) {
        this.passing.add(ownedBy, { ...who, ...traces }, []);
        return true;
      }
    }
    return this.passing.has(ownedBy, traces);
  }

  /** The owner of a camp sends someone out, and maybe keeps them out. */
  async sendOut(owner: string, camp: Camp, player: string, stays: boolean): Promise<SendOutResult> {
    const visit = this.moderation.at(camp, player);
    if (!visit || !camp.isOwnedBy(owner) || visit.visitor?.id === owner) return 'gone';
    if (visit.visitor?.role) return 'staff';
    if (!stays) {
      visit.close(CLOSE_KICKED, 'The owner sent them out');
      return 'done';
    }
    const account = visit.visitor?.id ?? null;
    if (account !== null) {
      const sql = await this.database.get();
      await sql`INSERT INTO kept_out (owner, account) VALUES (${owner}, ${account}) ON CONFLICT DO NOTHING`;
    }
    const { browser, address, name, look } = visit;
    this.passing.add(owner, { player, account, browser, address, name, look }, []);
    visit.close(CLOSE_BLOCKED, 'The owner does not want them there');
    return 'done';
  }

  async list(owner: string): Promise<KeptOut[]> {
    const sql = await this.database.get();
    const rows: { id: string; name: string | null; look: unknown }[] = await sql`
      SELECT kept_out.id, save->>'name' AS name, save->'look' AS look
      FROM kept_out JOIN accounts ON accounts.id = account
      WHERE owner = ${owner} ORDER BY kept_out.created_at DESC`;
    const guests = this.passing.guestsOf(owner).map(({ id, name, look }) => ({ id, name, look, isGuest: true }));
    return [
      ...guests,
      ...rows.map(({ id, name, look }) => ({
        id,
        name: cleanText(name ?? '', MAX_NAME_LENGTH) || 'Someone',
        look: parseSavedLook(look),
        isGuest: false,
      })),
    ];
  }

  async letIn(owner: string, id: string) {
    if (this.passing.remove(owner, id)) return;
    const sql = await this.database.get();
    const [row]: { account: string }[] = await sql`
      DELETE FROM kept_out WHERE id = ${id} AND owner = ${owner} RETURNING account`;
    if (row) this.passing.forgive(owner, row.account);
  }
}
