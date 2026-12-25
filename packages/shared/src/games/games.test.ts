import { describe, expect, test } from 'bun:test';

import type { Move, Position } from './board';
import { CHECKERS } from './checkers';
import { CHESS } from './chess';
import { Match, type GameName } from './match';

const put = (to: number): Move => ({ from: null, to });

/** How many ways there are to go on for so many moves. */
function count(position: Position, depth: number): number {
  const moves = CHESS.moves(position);
  if (depth === 1) return moves.length;
  return moves.reduce((sum, move) => sum + count(CHESS.play(position, move), depth - 1), 0);
}

/** The cell with a name such as `e2`. */
const cellOf = (name: string) => (Number(name[1]) - 1) * 8 + 'abcdefgh'.indexOf(name[0] ?? '');

/** A chess position as others write it down: from the far left, with numbers for empty cells. */
function read(text: string): Position {
  const [rows = '', turn, castles = '', skipped = '-'] = text.split(' ');
  const cells = rows
    .split('/')
    .toReversed()
    .map((row) => row.replace(/\d/g, (many) => '.'.repeat(Number(many))))
    .join('');
  return {
    cells,
    turn: turn === 'w' ? 0 : 1,
    castles: castles.replace('-', ''),
    skipped: skipped === '-' ? null : cellOf(skipped),
    quiet: 0,
  };
}
/** Moves such as `e2e4`. */
const moveOf = (text: string): Move => {
  const into = text[4] as Move['into'];
  return { from: cellOf(text.slice(0, 2)), to: cellOf(text.slice(2, 4)), ...(into && { into }) };
};
const playAll = (game: GameName, moves: readonly Move[]) => {
  const match = new Match(game);
  for (const move of moves) expect(match.play(move)).toBe(true);
  return match;
};

describe('tic-tac-toe', () => {
  test('three in a row win, and nothing can be put anywhere after that', () => {
    const match = playAll('ticTacToe', [4, 0, 2, 1, 6].map(put));
    expect(match.result).toBe(0);
    expect(match.rules.marked(match.position).toSorted()).toEqual([2, 4, 6]);
    expect(match.play(put(8))).toBe(false);
  });

  test('a full board without a winner is a draw', () => {
    expect(playAll('ticTacToe', [0, 1, 2, 4, 3, 5, 7, 6, 8].map(put)).result).toBe('draw');
  });

  test('nobody can use a cell twice', () => {
    expect(playAll('ticTacToe', [put(4)]).play(put(4))).toBe(false);
  });
});

describe('connect four', () => {
  test('discs only go on top of others', () => {
    const match = new Match('connectFour');
    expect(match.play(put(10))).toBe(false);
    expect(match.play(put(3))).toBe(true);
    expect(match.play(put(10))).toBe(true);
    expect(match.options.length).toBe(7);
  });

  test('four win in every direction, but not around the edge', () => {
    expect(playAll('connectFour', [0, 7, 1, 8, 2, 9, 3].map(put)).result).toBe(0);
    expect(playAll('connectFour', [0, 1, 7, 8, 14, 15, 2, 22].map(put)).result).toBe(1);
    expect(playAll('connectFour', [0, 1, 8, 2, 9, 3, 16, 10, 17, 6, 24].map(put)).result).toBe(0);
    // 5 and 6 at the end of a row, and 7 and 8 at the beginning of the next
    expect(playAll('connectFour', [5, 0, 6, 1, 7, 2, 8].map(put)).result).toBe(null);
  });
});

describe('checkers', () => {
  const at = (pieces: Record<number, string>, turn: 0 | 1 = 0): Position => ({
    cells: Array.from({ length: 64 }, (_, cell) => pieces[cell] ?? '.').join(''),
    turn,
    chain: null,
    quiet: 0,
  });

  test('it begins with seven moves for either side', () => {
    expect(CHECKERS.moves(CHECKERS.start).length).toBe(7);
    expect(CHECKERS.moves({ ...CHECKERS.start, turn: 1 }).length).toBe(7);
  });

  test('taking something is a must, and goes on while there is more', () => {
    const position = at({ 0: 'M', 9: 'm', 27: 'm', 6: 'M', 63: 'm' });
    expect(CHECKERS.moves(position)).toEqual([{ from: 0, to: 18 }]);
    const next = CHECKERS.play(position, { from: 0, to: 18 });
    expect(next).toMatchObject({ turn: 0, chain: 18 });
    expect(next.cells[9]).toBe('.');
    expect(CHECKERS.moves(next)).toEqual([{ from: 18, to: 36 }]);
    expect(CHECKERS.play(next, { from: 18, to: 36 })).toMatchObject({ turn: 1, chain: null });
  });

  test('men become kings at the far end, where their turn is over, and kings go back', () => {
    const position = at({ 41: 'M', 50: 'm', 52: 'm', 2: 'm' });
    const next = CHECKERS.play(position, { from: 41, to: 59 });
    expect(next.cells[59]).toBe('K');
    // It could take the other one as well
    expect(next.turn).toBe(1);
    expect(CHECKERS.moves({ ...next, turn: 0 })).toEqual([{ from: 59, to: 45 }]);
  });

  test('whoever can not move has lost', () => {
    expect(CHECKERS.result(at({ 0: 'M', 9: 'm', 18: 'm' }))).toBe(1);
    expect(CHECKERS.result(at({ 9: 'm' }))).toBe(1);
    expect(CHECKERS.result({ ...at({ 0: 'K', 63: 'k' }), quiet: 80 })).toBe('draw');
  });
});

describe('chess', () => {
  // Counted by many others: https://www.chessprogramming.org/Perft_Results
  test.each([
    ['rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -', [20, 400, 8902]],
    ['r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq -', [48, 2039]],
    ['8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -', [14, 191, 2812]],
    ['r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq -', [6, 264, 9467]],
    ['rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ -', [44, 1486]],
  ])('there are as many ways to go on as there should be: %s', (text, counts) => {
    for (const [i, known] of counts.entries()) expect(count(read(text), i + 1)).toBe(known);
  });

  test('the starting position is the usual one', () => {
    expect(CHESS.start).toEqual(read('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -'));
  });

  test('a king in danger is marked, and with no way out of it that is the end', () => {
    const match = playAll('chess', ['f2f3', 'e7e5', 'g2g4', 'd8h4'].map(moveOf));
    expect(match.result).toBe(1);
    expect(match.rules.marked(match.position)).toEqual([4]);
  });

  test('nobody wins without a way to go on, or with too little left', () => {
    expect(CHESS.result(read('7k/5Q2/6K1/8/8/8/8/8 b - -'))).toBe('draw');
    expect(CHESS.result(read('7k/8/6K1/8/8/8/8/B7 w - -'))).toBe('draw');
    expect(CHESS.result(read('7k/8/6K1/8/8/8/8/R7 b - -'))).toBe(null);
  });

  test('the same for the third time is a draw', () => {
    const around = ['g1f3', 'g8f6', 'f3g1', 'f6g8'].map(moveOf);
    expect(playAll('chess', around).result).toBe(null);
    expect(playAll('chess', [...around, ...around]).result).toBe('draw');
  });
});

test('playing the same moves again makes the same game', () => {
  for (const game of ['ticTacToe', 'connectFour', 'checkers', 'chess'] as const) {
    const match = new Match(game);
    // Any moves, but always the same ones
    for (let i = 0; i < 300 && match.result === null; i++)
      match.play(match.options[(i * 7919) % match.options.length]!);
    const again = new Match(game, structuredClone(match.moves));
    expect(again.position).toEqual(match.position);
    expect(again.result).toBe(match.result);
  }
});
