import { changed, EMPTY, lettered, otherSide, sideOf, type GameRules, type Move, type Position } from './board';

const SIZE = 8;
/** So many moves without taking anything or getting a man further is a draw. */
const QUIET = 80;
const MAN = 'm';
const KING = 'k';

/** They stand on the dark cells, as does the one to the left of whoever begins. */
export const isDark = (cell: number) => (Math.floor(cell / SIZE) + (cell % SIZE)) % 2 === 0;

/** Where a piece gets to by so many steps to a side, or null if that's off the board. */
function stepFrom(cell: number, x: number, y: number) {
  const [column, row] = [(cell % SIZE) + x, Math.floor(cell / SIZE) + y];
  return column < 0 || column >= SIZE || row < 0 || row >= SIZE ? null : row * SIZE + column;
}

/** Whether a move jumps over another piece, and which one that is. */
export const jumpedBy = ({ from, to }: Move) =>
  from !== null && Math.abs(Math.floor(from / SIZE) - Math.floor(to / SIZE)) === 2 ? (from + to) / 2 : null;

/** All that one piece can do: only jumps, or only steps. */
function movesOf(cells: string, from: number, jumps: boolean): Move[] {
  const piece = cells[from] ?? EMPTY;
  const side = sideOf(piece);
  if (side === null) return [];
  const ahead = side ? -1 : 1;
  const ways = piece.toLowerCase() === KING ? [ahead, -ahead] : [ahead];
  return ways.flatMap((y) =>
    [-1, 1].flatMap((x) => {
      const next = stepFrom(from, x, y);
      if (next === null) return [];
      if (!jumps) return cells[next] === EMPTY ? [{ from, to: next }] : [];
      const to = stepFrom(from, x * 2, y * 2);
      return to !== null && cells[to] === EMPTY && sideOf(cells[next]) === otherSide(side) ? [{ from, to }] : [];
    }),
  );
}

function moves({ cells, turn, chain }: Position): Move[] {
  if (chain !== null && chain !== undefined) return movesOf(cells, chain, true);
  const own = [...cells].flatMap((piece, cell) => (sideOf(piece) === turn ? [cell] : []));
  // Whoever can take something has to
  const jumps = own.flatMap((cell) => movesOf(cells, cell, true));
  return jumps.length ? jumps : own.flatMap((cell) => movesOf(cells, cell, false));
}

function play({ cells, turn, quiet = 0 }: Position, move: Move): Position {
  const { from, to } = move;
  if (from === null) return { cells, turn, quiet };
  const piece = cells[from] ?? EMPTY;
  const jumped = jumpedBy(move);
  const isMan = piece.toLowerCase() === MAN;
  const isCrowned = isMan && Math.floor(to / SIZE) === (turn ? 0 : SIZE - 1);
  const next = changed(cells, {
    [from]: EMPTY,
    [to]: isCrowned ? lettered(KING, turn) : piece,
    ...(jumped !== null && { [jumped]: EMPTY }),
  });
  // It goes on for as long as there's something to jump over, but not right after it became a king
  const goesOn = jumped !== null && !isCrowned && movesOf(next, to, true).length > 0;
  return {
    cells: next,
    turn: goesOn ? turn : otherSide(turn),
    chain: goesOn ? to : null,
    quiet: jumped !== null || isMan ? 0 : quiet + 1,
  };
}

const START = Array.from({ length: SIZE * SIZE }, (_, cell) => {
  if (!isDark(cell)) return EMPTY;
  const row = Math.floor(cell / SIZE);
  return row < 3 ? lettered(MAN, 0) : row > 4 ? lettered(MAN, 1) : EMPTY;
}).join('');

export const CHECKERS: GameRules = {
  columns: SIZE,
  rows: SIZE,
  start: { cells: START, turn: 0, chain: null, quiet: 0 },
  moves,
  play,
  // Whoever can't do anything has lost, with or without pieces
  result: (position) =>
    moves(position).length === 0 ? otherSide(position.turn) : (position.quiet ?? 0) >= QUIET ? 'draw' : null,
  marked: () => [],
};
