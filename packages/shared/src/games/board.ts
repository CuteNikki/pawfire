/** The one who begins is 0. */
export type Side = 0 | 1;
export const otherSide = (side: Side): Side => (side ? 0 : 1);

/** What a pawn can turn into. */
export const PROMOTIONS = ['q', 'r', 'b', 'n'] as const;
export type Promotion = (typeof PROMOTIONS)[number];

export interface Move {
  /** Null for a new piece. */
  from: number | null;
  to: number;
  into?: Promotion;
}

export interface Position {
  /** A letter for every cell, row by row from the one who begins, whose pieces are capital letters. */
  cells: string;
  turn: Side;
  /** The piece that has to go on, in the middle of a turn. */
  chain?: number | null;
  /** Which castling is still possible, as letters: to the king's or the queen's side. */
  castles?: string;
  /** The cell a pawn has just skipped. */
  skipped?: number | null;
  /** How many moves nothing has happened that can't be undone. */
  quiet?: number;
}

/** What makes a game. Cells are counted row by row, from the left of the one who begins. */
export interface GameRules {
  columns: number;
  rows: number;
  start: Position;
  /** All that whoever's turn it is can do. */
  moves: (position: Position) => Move[];
  /** What it's like after one of those. */
  play: (position: Position, move: Move) => Position;
  /** Who has won, or null while it goes on. */
  result: (position: Position) => Side | 'draw' | null;
  /** The cells to look at: those that won, or a king in danger. */
  marked: (position: Position) => readonly number[];
}

export const EMPTY = '.';
export const sideOf = (piece: string | undefined): Side | null =>
  piece === undefined || piece === EMPTY ? null : piece === piece.toUpperCase() ? 0 : 1;
/** A piece as the letter for one side. */
export const lettered = (piece: string, side: Side) => (side ? piece.toLowerCase() : piece.toUpperCase());

/** The cells with other pieces on some of them. */
export function changed(cells: string, changes: Readonly<Record<number, string>>) {
  const all = [...cells];
  for (const [cell, piece] of Object.entries(changes)) all[Number(cell)] = piece;
  return all.join('');
}
