import type { ServerEvent } from '@campfire/shared';

import { areApart } from '../address';

interface Running {
  id: string;
  account: string;
  address: string | null;
  send: (event: ServerEvent) => void;
}

/** The programs that are open right now, for a link in the browser of the same player to lead there. */
export class Programs {
  private running = new Map<string, Running>();

  /** Again with the same id for someone who only changed who they are. */
  open(one: Running) {
    this.running.delete(one.id);
    this.running.set(one.id, one);
  }

  close(id: string) {
    this.running.delete(id);
  }

  /** Has the one opened last go to a camp. Whether there is one, and where this player is now: not on another computer far away. */
  goTo(account: string, address: string | null, camp: { code: string | null; name: string }) {
    const mine = [...this.running.values()].filter((one) => one.account === account && !areApart(one.address, address));
    const one = mine.at(-1);
    one?.send({ type: 'go', camp });
    return one !== undefined;
  }
}
