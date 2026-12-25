interface Seat {
  /** Their id as a player. */
  id: string;
  /** Sends them out, as they play somewhere else now. */
  close: () => void;
}

/** Where each account plays. It's one place at a time, and the last one they went to counts. */
export class Seats {
  private seats = new Map<string, Seat>();

  /**
   * Has them play here from now on, and nowhere else. `was` is the id they had before, for those who come back after they
   * lost the connection: if they went on somewhere else in the meantime, they stay there. Returns whether they play here.
   */
  take(account: string, seat: Seat, was?: string) {
    const before = this.seats.get(account);
    if (was !== undefined && before && before.id !== was) return false;
    this.seats.set(account, seat);
    before?.close();
    return true;
  }

  leave(account: string, id: string) {
    if (this.seats.get(account)?.id === id) this.seats.delete(account);
  }
}
