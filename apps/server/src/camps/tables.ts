import {
  emptyTable,
  firstGame,
  Match,
  otherSeat,
  SEAT_REACH,
  seatAt,
  SEATS,
  THINK_TIME,
  type Ending,
  type GameName,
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
  /** Who is gone, by their ids: what they can be told by when they are back, and since when. It may be both. */
  away: Map<string, { browser: string | null; since: number }>;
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
    this.tables = props.map((prop) => ({ state: emptyTable(firstGame(prop)), match: null, away: new Map() }));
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

  /** Where someone sits, unless it's only kept for them. */
  seatOf(id: string) {
    const found = this.placeOf(id);
    return found?.table.away.has(id) ? null : found;
  }

  /** The same, also if they are gone. */
  private placeOf(id: string) {
    for (const [at, table] of this.tables.entries()) {
      const seat = SEATS.find((one) => table.state.seats[one] === id);
      if (seat !== undefined) return { at, table, seat };
    }
    return null;
  }

  /** Whether the seat was free, and whoever waits there wants to play the same. With two of them, it begins. */
  sit(id: string, at: number, seat: Seat, game: GameName) {
    const table = this.tables[at];
    if (!table || table.state.seats[seat] !== null || this.seatOf(id)) return false;
    const other = table.state.seats[otherSeat(seat)];
    if (other !== null && table.state.game !== game) return false;
    const seats = this.seated(table, seat, id);
    // Whoever has waited begins
    if (other !== null) this.begin(at, table, game, seats, otherSeat(seat));
    else this.wait(at, table, game, seats);
    return true;
  }

  /** Getting up in the middle of a game loses it. */
  getUp(id: string) {
    if (this.seatOf(id)) this.giveAway(id);
  }

  /** The same for someone who is gone and whom nobody waits for anymore. */
  giveAway(id: string) {
    const found = this.placeOf(id);
    if (found) this.free(found.at, found.table, found.seat, 'left');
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

  /** Someone wants to play that next. Once both want the same, the other one begins. */
  next(id: string, game: GameName) {
    const found = this.seatOf(id);
    if (!found || this.isOn(found.table)) return;
    const { at, table, seat } = found;
    const { state } = table;
    if (state.seats[otherSeat(seat)] === null) {
      this.wait(at, table, game, state.seats);
      return;
    }
    const wants = seat ? ([state.wants[0], game] as const) : ([game, state.wants[1]] as const);
    if (wants[0] === wants[1]) this.begin(at, table, game, state.seats, otherSeat(state.first));
    else this.change(at, table, { ...state, wants });
  }

  /** Someone sits there alone. */
  private wait(at: number, table: Table, game: GameName, seats: TableState['seats']) {
    table.match = null;
    this.change(at, table, { ...emptyTable(game), seats });
  }

  /** Someone isn't at the camp anymore. They may only have lost the connection. */
  leave(id: string, browser: string | null) {
    const found = this.seatOf(id);
    if (!found) return;
    const { table } = found;
    if (this.isOn(table)) table.away.set(id, { browser, since: this.now() });
    else this.getUp(id);
  }

  /** Someone is back, with another id than before. Everyone knows that one, but nobody else knows their browser's. */
  comeBack(was: string, id: string, browser: string | null) {
    const found = this.placeOf(was);
    const away = found?.table.away.get(was);
    if (!found || !away || browser === null || away.browser !== browser) return;
    const { at, table, seat } = found;
    table.away.delete(was);
    this.change(at, table, { ...table.state, seats: this.seated(table, seat, id) });
  }

  /** For calling about once a second: nobody waits forever for someone else. */
  goOn() {
    const now = this.now();
    for (const [at, table] of this.tables.entries()) {
      const tooLate = [...table.away].filter(([, { since }]) => now > since + COMES_BACK);
      for (const [id] of tooLate) this.giveAway(id);
      const { match, state } = table;
      if (match && this.isOn(table) && now > state.until)
        this.free(at, table, seatOfSide(state, match.position.turn), 'slow');
    }
  }

  private isOn({ state }: Table) {
    return state.moves !== null && state.ended === null;
  }

  private seated({ state: { seats } }: Table, seat: Seat, id: string | null): TableState['seats'] {
    return seat ? [seats[0], id] : [id, seats[1]];
  }

  private begin(at: number, table: Table, game: GameName, seats: TableState['seats'], first: Seat) {
    table.match = new Match(game);
    table.away.clear();
    this.change(at, table, { ...emptyTable(game), seats, first, moves: [], until: this.now() + THINK_TIME });
  }

  private end(at: number, table: Table, ended: Ending) {
    this.change(at, table, { ...table.state, ended });
  }

  /** Someone's seat is free again, in the middle of a game or not. */
  private free(at: number, table: Table, seat: Seat, how: 'left' | 'slow') {
    const isOn = this.isOn(table);
    table.away.delete(table.state.seats[seat] ?? '');
    const seats = this.seated(table, seat, null);
    const { state } = table;
    if (seats[otherSeat(seat)] === null) {
      table.match = null;
      this.change(at, table, emptyTable(state.game));
      return;
    }
    const ended = isOn ? { winner: otherSeat(seat), how } : state.ended;
    this.change(at, table, { ...state, seats, ended, wants: [null, null] });
  }

  private change(at: number, table: Table, state: TableState) {
    table.state = state;
    this.tell({ type: 'table', table: at, state });
  }
}
