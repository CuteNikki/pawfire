import { GAMES, type GameName, type Move } from '../games';
import { beside, type Point, type Prop } from '../land/props';

/** The two sides of a table that people sit on. */
export type Seat = 0 | 1;
export const SEATS = [0, 1] as const satisfies readonly Seat[];
export const otherSeat = (seat: Seat): Seat => (seat ? 0 : 1);

/**
 * A table with a bench on two sides of it, in metres: half its width and depth, and how high it is, and where the
 * benches are.
 */
export const TABLE = {
  half: 0.46,
  depth: 0.42,
  height: 0.5,
  bench: { from: 0.58, to: 0.86, height: 0.24 },
} as const;
/** How much room one needs all around, in metres. */
export const TABLE_ROOM = 1.4;

/**
 * Where they are around the fire on everyone's island: how far around it and how far away from it. Any game can be played
 * at any of them, but there's a different one on each at first, to see what there is.
 */
export const TABLES: readonly { game: GameName; turn: number; away: number }[] = [
  { game: 'chess', turn: -0.66, away: 9.6 },
  { game: 'checkers', turn: 0.7, away: 9.6 },
  { game: 'connectFour', turn: 2.45, away: 9.6 },
  { game: 'ticTacToe', turn: -2.05, away: 9.6 },
];
/** The tables on an island, in the order they have in `props`. */
export const tablesOn = (props: readonly Prop[]) => props.filter(({ kind }) => kind === 'table');

/** How far from a seat someone can be to sit down there, or before they have left it, in metres. */
export const SEAT_REACH = 3;

/** Where someone sits, and which way they look. */
export function seatAt(table: Prop, seat: Seat): Point & { y: number; yaw: number } {
  const { from, to, height } = TABLE.bench;
  const side = seat ? -1 : 1;
  const spot = beside(table, table.rotation, (side * (from + to)) / 2);
  return { ...spot, y: table.y + height, yaw: table.rotation + (seat ? 0 : Math.PI) };
}

/** How a game ended. Those who were `slow` or `left` have lost. */
export interface Ending {
  winner: Seat | null;
  how: 'played' | 'gaveUp' | 'left' | 'slow';
}

/** What's going on at a table. */
export interface TableState {
  /** The one that's played, or was played there last. */
  game: GameName;
  /** The ids of those who sit there. */
  seats: readonly [string | null, string | null];
  /** Who began. */
  first: Seat;
  /** What was played by now, or null while someone waits for another one. */
  moves: readonly Move[] | null;
  /** Null while it goes on. */
  ended: Ending | null;
  /** Until when whoever's turn it is has to move, on the server's clock in ms. */
  until: number;
  /** What each of them wants to play next, once it's over. */
  wants: readonly [GameName | null, GameName | null];
}

/** A table with nobody at it. */
export const emptyTable = (game: GameName): TableState => ({
  game,
  seats: [null, null],
  first: 0,
  moves: null,
  ended: null,
  until: 0,
  wants: [null, null],
});
/** Which game is on a table before anyone has played there. */
export const firstGame = ({ shape }: Prop): GameName => GAMES[shape] ?? GAMES[0];

/** How long someone can think about a move, in ms. */
export const THINK_TIME = 180_000;
