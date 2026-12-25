import {
  changed,
  EMPTY,
  lettered,
  otherSide,
  PROMOTIONS,
  sideOf,
  type GameRules,
  type Move,
  type Position,
  type Side,
} from './board';

const SIZE = 8;
/** So many moves without taking anything or moving a pawn is a draw. */
const QUIET = 100;

type Step = readonly [x: number, y: number];
const STRAIGHT: readonly Step[] = [
  [1, 0],
  [-1, 0],
  [0, 1],
  [0, -1],
];
const DIAGONAL: readonly Step[] = [
  [1, 1],
  [1, -1],
  [-1, 1],
  [-1, -1],
];
const LEAPS: readonly Step[] = [
  [1, 2],
  [2, 1],
  [2, -1],
  [1, -2],
  [-1, -2],
  [-2, -1],
  [-2, 1],
  [-1, 2],
];
/** Where each of them goes, and whether it goes on until something is in the way. */
const WAYS: Record<string, { steps: readonly Step[]; slides: boolean }> = {
  r: { steps: STRAIGHT, slides: true },
  b: { steps: DIAGONAL, slides: true },
  q: { steps: [...STRAIGHT, ...DIAGONAL], slides: true },
  n: { steps: LEAPS, slides: false },
  k: { steps: [...STRAIGHT, ...DIAGONAL], slides: false },
};

const rowOf = (cell: number) => Math.floor(cell / SIZE);
function stepFrom(cell: number, [x, y]: Step) {
  const [column, row] = [(cell % SIZE) + x, rowOf(cell) + y];
  return column < 0 || column >= SIZE || row < 0 || row >= SIZE ? null : row * SIZE + column;
}

/** The cells a piece reaches from somewhere, up to the first one with something on it. */
function reach(cells: string, from: number, { steps, slides }: { steps: readonly Step[]; slides: boolean }) {
  return steps.flatMap((step) => {
    const found: number[] = [];
    let at = stepFrom(from, step);
    while (at !== null) {
      found.push(at);
      if (!slides || cells[at] !== EMPTY) break;
      at = stepFrom(at, step);
    }
    return found;
  });
}

const ahead = (side: Side) => (side ? -1 : 1);

/** Whether one side could take what's on a cell. */
function isAttacked(cells: string, cell: number, by: Side) {
  // As seen from there: whatever could be reached like a rook can be reached by a rook
  for (const [piece, way] of Object.entries(WAYS)) {
    if (reach(cells, cell, way).some((at) => cells[at] === lettered(piece, by))) return true;
  }
  return [-1, 1].some((x) => {
    const at = stepFrom(cell, [x, -ahead(by)]);
    return at !== null && cells[at] === lettered('p', by);
  });
}

const kingOf = (cells: string, side: Side) => cells.indexOf(lettered('k', side));
const isInCheck = (cells: string, side: Side) => isAttacked(cells, kingOf(cells, side), otherSide(side));

function pawnMoves(position: Position, from: number): Move[] {
  const { cells, turn, skipped } = position;
  const way = ahead(turn);
  const targets: number[] = [];
  const next = stepFrom(from, [0, way]);
  if (next !== null && cells[next] === EMPTY) {
    targets.push(next);
    const second = stepFrom(from, [0, way * 2]);
    if (rowOf(from) === (turn ? SIZE - 2 : 1) && second !== null && cells[second] === EMPTY) targets.push(second);
  }
  for (const x of [-1, 1]) {
    const at = stepFrom(from, [x, way]);
    if (at !== null && (sideOf(cells[at]) === otherSide(turn) || at === skipped)) targets.push(at);
  }
  return targets.flatMap((to) =>
    rowOf(to) === 0 || rowOf(to) === SIZE - 1 ? PROMOTIONS.map((into) => ({ from, to, into })) : [{ from, to }],
  );
}

/** The king and a rook, if neither has moved, nothing is between them, and the king isn't in danger on the way. */
function castling({ cells, turn, castles = '' }: Position): Move[] {
  const king = kingOf(cells, turn);
  const other = otherSide(turn);
  const isFree = (...steps: number[]) => steps.every((step) => cells[king + step] === EMPTY);
  const isSafe = (...steps: number[]) => steps.every((step) => !isAttacked(cells, king + step, other));
  const moves: Move[] = [];
  if (castles.includes(lettered('k', turn)) && isFree(1, 2) && isSafe(0, 1, 2))
    moves.push({ from: king, to: king + 2 });
  if (castles.includes(lettered('q', turn)) && isFree(-1, -2, -3) && isSafe(0, -1, -2))
    moves.push({ from: king, to: king - 2 });
  return moves;
}

/** A corner or a king that something moves from or to can't be castled with anymore. */
const CASTLES: Readonly<Record<number, string>> = { 0: 'Q', 4: 'KQ', 7: 'K', 56: 'q', 60: 'kq', 63: 'k' };

function play({ cells, turn, castles = '', skipped, quiet = 0 }: Position, { from, to, into }: Move): Position {
  if (from === null) return { cells, turn, castles, quiet };
  const piece = cells[from] ?? EMPTY;
  const kind = piece.toLowerCase();
  const changes: Record<number, string> = { [from]: EMPTY, [to]: into ? lettered(into, turn) : piece };
  if (kind === 'p' && to === skipped) changes[to - ahead(turn) * SIZE] = EMPTY;
  if (kind === 'k' && Math.abs(to - from) === 2) {
    const isShort = to > from;
    changes[isShort ? from + 3 : from - 4] = EMPTY;
    changes[isShort ? from + 1 : from - 1] = lettered('r', turn);
  }
  const lost = `${CASTLES[from] ?? ''}${CASTLES[to] ?? ''}`;
  return {
    cells: changed(cells, changes),
    turn: otherSide(turn),
    castles: [...castles].filter((letter) => !lost.includes(letter)).join(''),
    skipped: kind === 'p' && Math.abs(to - from) === SIZE * 2 ? (from + to) / 2 : null,
    quiet: kind === 'p' || cells[to] !== EMPTY ? 0 : quiet + 1,
  };
}

function moves(position: Position): Move[] {
  const { cells, turn } = position;
  const all = [...cells].flatMap((piece, from): Move[] => {
    if (sideOf(piece) !== turn) return [];
    if (piece.toLowerCase() === 'p') return pawnMoves(position, from);
    const way = WAYS[piece.toLowerCase()];
    if (!way) return [];
    return reach(cells, from, way).flatMap((to) => (sideOf(cells[to]) === turn ? [] : [{ from, to }]));
  });
  // Nobody may leave their own king in danger
  return [...all.filter((move) => !isInCheck(play(position, move).cells, turn)), ...castling(position)];
}

/** With only a king and one small piece, nobody can win anymore. */
const isTooFew = (cells: string) => {
  const rest = [...cells.toLowerCase()].filter((piece) => piece !== EMPTY && piece !== 'k');
  return rest.length === 0 || (rest.length === 1 && 'bn'.includes(rest[0] ?? ''));
};

export const CHESS: GameRules = {
  columns: SIZE,
  rows: SIZE,
  start: {
    cells: ['RNBQKBNR', 'PPPPPPPP', EMPTY.repeat(SIZE * 4), 'pppppppp', 'rnbqkbnr'].join(''),
    turn: 0,
    castles: 'KQkq',
    skipped: null,
    quiet: 0,
  },
  moves,
  play,
  result: (position) => {
    const { cells, turn, quiet = 0 } = position;
    if (moves(position).length === 0) return isInCheck(cells, turn) ? otherSide(turn) : 'draw';
    return quiet >= QUIET || isTooFew(cells) ? 'draw' : null;
  },
  marked: ({ cells, turn }) => (isInCheck(cells, turn) ? [kingOf(cells, turn)] : []),
};
