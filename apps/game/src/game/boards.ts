import * as THREE from 'three';

import {
  createRandom,
  otherSeat,
  PROMOTIONS,
  sideOf,
  TABLE,
  tablesOn,
  type Ending,
  type GameName,
  type Move,
  type Promotion,
  type Prop,
  type Seat,
  type TableState,
} from '@campfire/shared';

import { BoardView } from './board-view';
import { FairyLights } from './fairy-lights';
import { land } from './here';
import type { Glowing } from './lamp';
import { PieceMaker } from './pieces';
import { LANTERN } from './table';

/** Pieces further away than this can't be told apart, in metres. */
const SEEN = 34;
/** What a lantern looks like, and where its light comes from: above the board, for all of it to have some. */
const GLASS = { color: '#ffc163', size: 0.019, glow: 0.26 };
const SHINES = { bright: 0.62, across: 0.2, high: 0.5 };

/** What a player who sits at a table sees of their game, besides the board. */
export interface Play {
  game: GameName;
  /** The id of the other one. */
  other: string | null;
  /** Whether it goes on, and whose turn it is. */
  turn: 'mine' | 'theirs' | null;
  /** How it went, or null before that and while it goes on. */
  outcome: { result: 'won' | 'lost' | 'draw'; how: Ending['how'] } | null;
  /** Whether the king of whoever's turn it is, is in danger. */
  check: boolean;
  /** What their pawn would become, while they have to say so. */
  promotes: Promotion | null;
  /** Who wants to play once more. */
  again: { mine: boolean; theirs: boolean };
  /** Until when whoever's turn it is has to move, on the server's clock. */
  until: number;
}

/** All tables of the island, and what the player does at theirs. */
export class Boards {
  readonly root = new THREE.Group();
  readonly views: readonly BoardView[];
  /** The light of their lanterns, once it gets dark. */
  readonly lights: readonly (Glowing & { glow: number })[];
  private glasses: FairyLights | null;
  private maker = new PieceMaker();
  private ray = new THREE.Raycaster();
  cursor: number | null = null;
  private picked: number | null = null;
  /** A pawn that got to the end, before it's clear what it becomes. */
  private promoting: Move | null = null;
  private into: Promotion = PROMOTIONS[0];

  constructor() {
    this.views = tablesOn(land.props).map((table) => new BoardView(table, this.maker));
    const spotOn = (view: BoardView, across: number, high: number) =>
      view.root.localToWorld(new THREE.Vector3(across, TABLE.height + high, 0));
    this.lights = this.views.map((view) => ({ glow: 0, middle: spotOn(view, SHINES.across, SHINES.high) }));
    this.glasses = this.views.length
      ? new FairyLights(
          createRandom(31),
          this.views.map((view) => ({ ...GLASS, at: spotOn(view, LANTERN.across, LANTERN.glass) })),
        )
      : null;
    this.root.add(...this.views.map(({ root }) => root));
    if (this.glasses) this.root.add(this.glasses.root);
  }

  set(at: number, state: TableState) {
    this.views[at]?.set(state);
  }

  played(at: number, move: Move, until: number) {
    this.views[at]?.played(move, until);
  }

  /** Where someone sits. */
  seatOf(id: string): { at: number; view: BoardView; seat: Seat; table: Prop } | null {
    for (const [at, view] of this.views.entries()) {
      const seat = view.state?.seats.indexOf(id) ?? -1;
      if (seat === 0 || seat === 1) return { at, view, seat, table: view.table };
    }
    return null;
  }

  /** What someone who sits at a table looks at, while they play. */
  watchedBy(id: string) {
    const { view } = this.seatOf(id) ?? {};
    return view?.state?.moves ? view.middle : null;
  }

  /** What there is to say about the game of someone who sits at a table. */
  playOf(id: string): Play | null {
    const found = this.seatOf(id);
    const { state, match, game } = found?.view ?? {};
    if (!found || !state || !game) return null;
    const { seat } = found;
    const { ended, again, until, seats } = state;
    const other = otherSeat(seat);
    const isOn = match && !match.result && !ended;
    const isMine = isOn && this.isTurnOf(found.view, seat);
    const outcome = ended && {
      result: ended.winner === null ? ('draw' as const) : ended.winner === seat ? ('won' as const) : ('lost' as const),
      how: ended.how,
    };
    return {
      game,
      other: seats[other],
      turn: isOn ? (isMine ? 'mine' : 'theirs') : null,
      outcome,
      check: Boolean(isOn && game === 'chess' && found.view.marked.length),
      promotes: this.promoting && this.into,
      again: { mine: again[seat], theirs: again[other] },
      until,
    };
  }

  private isTurnOf({ state, match }: BoardView, seat: Seat) {
    if (!state || !match || match.result !== null || state.ended) return false;
    return (match.position.turn === 0) === (seat === state.first);
  }

  /** Whether pieces go from one cell to another in the player's game, rather than come from beside the board. */
  moves = (id: string) => this.seatOf(id)?.view.match?.options.some(({ from }) => from !== null) ?? false;

  /** Whether they have picked a piece. */
  get holds() {
    return this.picked !== null;
  }

  /** The player points at something in the picture, from -1 to 1, or at nothing. */
  point(id: string, spot: THREE.Vector2 | null, camera: THREE.Camera) {
    const found = this.seatOf(id);
    if (!found) return;
    if (!spot) return this.setCursor(found.view, found.seat, null);
    this.ray.setFromCamera(spot, camera);
    this.setCursor(found.view, found.seat, found.view.cellAt(this.ray));
  }

  /** The same with keys or a stick: one cell further, as seen from their seat. */
  steer(id: string, x: number, y: number) {
    const found = this.seatOf(id);
    const { match, state } = found?.view ?? {};
    if (!found || !match || !state) return;
    const { view, seat } = found;
    if (this.promoting) {
      const next = PROMOTIONS.indexOf(this.into) + x;
      this.into = PROMOTIONS[THREE.MathUtils.clamp(next, 0, PROMOTIONS.length - 1)] ?? this.into;
      return;
    }
    const { columns, rows } = match.rules;
    const way = seat === state.first ? 1 : -1;
    if (view.stands) {
      const start = this.cursor === null ? Math.floor(columns / 2) : (this.cursor % columns) + x * way;
      const ways = match.options.toSorted(
        (a, b) => Math.abs((a.to % columns) - start) - Math.abs((b.to % columns) - start),
      );
      const isAhead = ({ to }: Move) =>
        this.cursor === null || ((to % columns) - (this.cursor % columns)) * x * way > 0;
      const next = ways.find(isAhead);
      if (next) this.setCursor(view, seat, next.to);
      return;
    }
    const from = this.cursor ?? Math.floor(rows / 2) * columns + Math.floor(columns / 2) - x * way - y * way * columns;
    const column = THREE.MathUtils.clamp((from % columns) + x * way, 0, columns - 1);
    const row = THREE.MathUtils.clamp(Math.floor(from / columns) + y * way, 0, rows - 1);
    this.setCursor(view, seat, row * columns + column);
  }

  private setCursor(view: BoardView, seat: Seat, cell: number | null) {
    if (cell === this.cursor) return;
    this.cursor = cell;
    this.show(view, seat);
  }

  /** Picks up what's under the cursor, or puts it there. Returns a move once it's clear which one. */
  pick(id: string, withKeys: boolean): { move: Move; at: number } | null {
    const found = this.seatOf(id);
    if (!found) return null;
    const { view, seat } = found;
    const { match } = view;
    const { cursor } = this;
    // Clicking somewhere else means neither of them
    if (this.promoting && withKeys) return this.promote(id, this.into);
    if (!match || !this.isTurnOf(view, seat) || cursor === null) return null;
    const options = match.options.filter(({ from, to }) => to === cursor && from === this.picked);
    const [move] = options;
    if (move) {
      this.picked = null;
      this.promoting = options.length > 1 ? move : null;
      this.into = PROMOTIONS[0];
      if (!this.promoting) this.cursor = null;
      this.show(view, seat);
      return this.promoting ? null : { move, at: match.moves.length };
    }
    const isOwn = sideOf(match.position.cells[cursor]) === match.position.turn;
    this.promoting = null;
    this.picked = isOwn && cursor !== this.picked && match.options.some(({ from }) => from === cursor) ? cursor : null;
    this.show(view, seat);
    return null;
  }

  /** What a pawn becomes, or null to leave it where it was. */
  promote(id: string, into: Promotion | null): { move: Move; at: number } | null {
    const found = this.seatOf(id);
    const { promoting } = this;
    this.promoting = null;
    if (!found) return null;
    this.cursor = null;
    this.show(found.view, found.seat);
    const at = found.view.match?.moves.length ?? 0;
    return promoting && into ? { move: { ...promoting, into }, at } : null;
  }

  /** After something has changed at the player's table. */
  refresh(id: string) {
    const found = this.seatOf(id);
    this.promoting = null;
    if (!found || !this.isTurnOf(found.view, found.seat)) this.picked = null;
    for (const view of this.views) if (view !== found?.view) view.show(null);
    if (found) this.show(found.view, found.seat);
    else this.cursor = null;
  }

  private show(view: BoardView, seat: Seat) {
    const { match } = view;
    if (!match || !this.isTurnOf(view, seat)) {
      view.show(null);
      return;
    }
    const { cursor, promoting } = this;
    const picked = promoting?.from ?? this.picked;
    const targets = promoting
      ? [promoting.to]
      : picked === null
        ? []
        : [...new Set(match.options.filter(({ from }) => from === picked).map(({ to }) => to))];
    view.show({ cursor, picked, targets });
  }

  /** `dark` is how dark it is, from 0 to 1, and `height` that of the picture, in pixels. */
  update(seconds: number, eyes: THREE.Vector3, dark: number, height: number) {
    for (const light of this.lights) light.glow = dark * SHINES.bright;
    this.glasses?.update(seconds, dark, height);
    for (const view of this.views) {
      view.root.visible = view.root.position.distanceTo(eyes) < SEEN;
      if (view.root.visible) view.update(seconds);
    }
  }

  dispose() {
    for (const view of this.views) view.dispose();
    this.glasses?.dispose();
    this.maker.dispose();
  }
}
