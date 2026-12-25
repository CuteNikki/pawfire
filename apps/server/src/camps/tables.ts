import {
  EMPTY_TABLE,
  GAMES,
  Match,
  otherSeat,
  SEAT_REACH,
  seatAt,
  SEATS,
  THINK_TIME,
  type Ending,
  type Move,
  type Pose,
  type Prop,
  type Seat,
  type ServerEvent,
  type TableState,
} from '@campfire/shared';

/** How long a seat is kept for someone who lost the connection in the middle of a game, in ms. */
const COMES_BACK = 20_000;

interface Table {
  state: TableState;
  /** The game, while there is one or the last one still stands there. */
  match: Match | null;
  /** Who is gone, and since when. */
  away: { id: string; since: number } | null;
}

/** Who begins sits on that side, and the other one is the other side of the board. */
const seatOfSide = ({ first }: TableState, side: 0 | 1): Seat => (side ? otherSeat(first) : first);

/** The tables of a camp: who sits there, and what they play. */
export class Tables {
  private tables: Table[];

  constructor(
    private props: readonly Prop[],
    private now: () => number,
    private tell: (event: ServerEvent) => void,
  ) {
    this.tables = props.map(() => ({ state: EMPTY_TABLE, match: null, away: null }));
  }

  get states() {
    return this.tables.map(({ state }) => state);
  }

  /** Whether someone is at a seat, or close enough to sit down there. */
  isAt({ x, y, z }: Pose, table: number, seat: Seat) {
    const prop = this.props[table];
    const at = prop && seatAt(prop, seat);
    return at !== undefined && Math.hypot(at.x - x, at.y - y, at.z - z) < SEAT_REACH;
  }

  /** Where someone sits. */
  seatOf(id: string) {
    for (const [at, table] of this.tables.entries()) {
      const seat = SEATS.find((one) => table.state.seats[one] === id);
      if (seat !== undefined) return { at, table, seat };
    }
    return null;
  }

  /** Whether the seat was free. With two of them, it begins. */
  sit(id: string, at: number, seat: Seat) {
    const table = this.tables[at];
    if (!table || table.state.seats[seat] !== null || this.seatOf(id)) return false;
    const other = table.state.seats[otherSeat(seat)];
    const seats = this.seated(table, seat, id);
    // Whoever has waited begins
    if (other !== null) this.begin(at, table, seats, otherSeat(seat));
    else this.change(at, table, { ...EMPTY_TABLE, seats });
    return true;
  }

  /** Getting up in the middle of a game loses it. */
  getUp(id: string) {
    const found = this.seatOf(id);
    if (!found) return;
    const { at, table, seat } = found;
    this.free(at, table, seat, 'left');
  }

  play(id: string, move: Move, before: number) {
    const found = this.seatOf(id);
    const { match, state } = found?.table ?? {};
    if (!found || !match || !state || state.ended || match.moves.length !== before) return;
    const { at, table, seat } = found;
    if (seatOfSide(state, match.position.turn) !== seat || !match.play(move)) return;
    const until = this.now() + THINK_TIME;
    table.state = { ...state, moves: [...match.moves], until };
    // All of the moves only go to those who come later
    this.tell({ type: 'played', table: at, move: match.moves.at(-1) ?? move, until });
    const { result } = match;
    if (result === null) return;
    this.end(at, table, { winner: result === 'draw' ? null : seatOfSide(state, result), how: 'played' });
  }

  giveUp(id: string) {
    const found = this.seatOf(id);
    if (!found || !this.isOn(found.table)) return;
    this.end(found.at, found.table, { winner: otherSeat(found.seat), how: 'gaveUp' });
  }

  /** The other one begins, once both want to. */
  again(id: string) {
    const found = this.seatOf(id);
    if (!found?.table.state.ended) return;
    const { at, table, seat } = found;
    const { state } = table;
    if (state.seats[otherSeat(seat)] === null) return;
    const again = seat ? ([state.again[0], true] as const) : ([true, state.again[1]] as const);
    if (again[0] && again[1]) this.begin(at, table, state.seats, otherSeat(state.first));
    else this.change(at, table, { ...state, again });
  }

  /** Someone isn't at the camp anymore. They may only have lost the connection. */
  leave(id: string) {
    const found = this.seatOf(id);
    if (!found) return;
    const { table } = found;
    if (this.isOn(table) && !table.away) table.away = { id, since: this.now() };
    else this.getUp(id);
  }

  /** Someone is back, with another id than before. */
  comeBack(was: string, id: string) {
    const found = this.seatOf(was);
    if (!found || found.table.away?.id !== was) return;
    const { at, table, seat } = found;
    table.away = null;
    this.change(at, table, { ...table.state, seats: this.seated(table, seat, id) });
  }

  /** For calling about once a second: nobody waits forever for someone else. */
  goOn() {
    const now = this.now();
    for (const [at, table] of this.tables.entries()) {
      const { away, match, state } = table;
      if (away && now > away.since + COMES_BACK) this.getUp(away.id);
      else if (match && this.isOn(table) && now > state.until)
        this.free(at, table, seatOfSide(state, match.position.turn), 'slow');
    }
  }

  private isOn({ state }: Table) {
    return state.moves !== null && state.ended === null;
  }

  private seated({ state: { seats } }: Table, seat: Seat, id: string | null): TableState['seats'] {
    return seat ? [seats[0], id] : [id, seats[1]];
  }

  private begin(at: number, table: Table, seats: TableState['seats'], first: Seat) {
    const game = GAMES[this.props[at]?.shape ?? 0];
    if (!game) return;
    table.match = new Match(game);
    table.away = null;
    this.change(at, table, { ...EMPTY_TABLE, seats, first, moves: [], until: this.now() + THINK_TIME });
  }

  private end(at: number, table: Table, ended: Ending) {
    this.change(at, table, { ...table.state, ended });
  }

  /** Someone's seat is free again, in the middle of a game or not. */
  private free(at: number, table: Table, seat: Seat, how: 'left' | 'slow') {
    const isOn = this.isOn(table);
    if (table.away?.id === table.state.seats[seat]) table.away = null;
    const seats = this.seated(table, seat, null);
    const { state } = table;
    if (seats[otherSeat(seat)] === null) {
      table.match = null;
      this.change(at, table, EMPTY_TABLE);
      return;
    }
    const ended = isOn ? { winner: otherSeat(seat), how } : state.ended;
    this.change(at, table, { ...state, seats, ended, again: [false, false] });
  }

  private change(at: number, table: Table, state: TableState) {
    table.state = state;
    this.tell({ type: 'table', table: at, state });
  }
}
