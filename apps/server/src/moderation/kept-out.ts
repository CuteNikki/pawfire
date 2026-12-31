import { CLOSE_BLOCKED, CLOSE_KICKED, mayAct, parseSavedLook, type KeptOut, type SendOutResult } from '@pawfire/shared';

import type { Camp } from '../camps/camp';
import type { Place, Team } from '../camps/team';
import type { Database } from '../database';
import { PassingBlocks, type Traces } from '../friends/passing-blocks';
import { nameIn } from '../words/names';
import type { Moderation, Person } from './moderation';

/** Whom owners don't want at their camp, without having blocked them. Guests stay out for a day. */
export class Doors {
  /** Guests, and those with an account who could come back as one, by the owner's account. */
  private passing: PassingBlocks;
  /** Someone is about to be sent out of a camp. */
  onSentOut: (account: string, camp: Camp) => void = () => {};

  constructor(
    private database: Database,
    private moderation: Moderation,
    private team: Team,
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

  /** The owner of a camp or someone who helps them sends someone out, and maybe keeps them out. */
  async sendOut(by: string, { id, camp, rank }: Place, player: string, stays: boolean): Promise<SendOutResult> {
    const visit = this.moderation.at(camp, player);
    const owner = camp.ownedBy;
    const account = visit?.visitor?.id ?? null;
    if (!visit || owner === null || account === by) return 'gone';
    if (visit.visitor?.role) return 'staff';
    if (!mayAct(rank, camp.rankOf(account))) return 'team';
    const about = { account, name: visit.name, look: visit.look };
    if (account !== null) this.onSentOut(account, camp);
    if (!stays) {
      // Whoever is out already hears nothing else, and tells by these very words that it was no game moderator
      visit.close(CLOSE_KICKED, 'The owner sent them out');
      void this.team.history.add(id, { action: 'send-out', by, about });
      return 'done';
    }
    let isNew = true;
    if (account !== null) {
      const sql = await this.database.get();
      const added: unknown[] = await sql`
        INSERT INTO kept_out (owner, account) VALUES (${owner}, ${account}) ON CONFLICT DO NOTHING RETURNING id`;
      // Asked for twice at once
      isNew = added.length > 0;
    }
    const { browser, address, name, look } = visit;
    this.passing.add(owner, { player, account, browser, address, name, look }, []);
    visit.close(CLOSE_BLOCKED, 'The owner does not want them there');
    if (isNew) void this.team.history.add(id, { action: 'keep-out', by, about });
    if (account !== null) await this.team.forget(owner, account);
    return 'done';
  }

  async list({ camp: { ownedBy: owner } }: Place): Promise<KeptOut[]> {
    if (owner === null) return [];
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
        name: nameIn(name),
        look: parseSavedLook(look),
        isGuest: false,
      })),
    ];
  }

  async letIn(by: string, { id: place, camp: { ownedBy: owner } }: Place, id: string) {
    if (owner === null) return;
    const guest = this.passing.guestsOf(owner).find((one) => one.id === id);
    if (this.passing.remove(owner, id)) {
      if (guest) void this.team.history.add(place, { action: 'let-in', by, about: { ...guest, account: null } });
      return;
    }
    const sql = await this.database.get();
    const [row]: { account: string }[] = await sql`
      DELETE FROM kept_out WHERE id = ${id} AND owner = ${owner} RETURNING account`;
    if (!row) return;
    this.passing.forgive(owner, row.account);
    void this.team.history.add(place, { action: 'let-in', by, about: { account: row.account, name: '', look: null } });
  }
}
