import { describe, expect, test } from 'bun:test';

import { emptyTable, GAMES, HUB, type GameName, type Move, type TableState } from '@campfire/shared';

import { Boards } from './boards';
import { moveTo } from './here';

moveTo(HUB);
const [ANN, BEN] = ['ann', 'ben'];

/** Ann and Ben at the table for a game, where Ann begins. */
function sitAt(game: GameName, moves: readonly Move[] = [], change: Partial<TableState> = {}) {
  const boards = new Boards();
  // Any table will do
  const at = 2;
  boards.set(at, { ...emptyTable(game), seats: [ANN, BEN], moves, ...change });
  return { boards, at };
}

/** Goes there with the keys, from wherever the cursor is. */
function goTo(boards: Boards, id: string, cell: number, mirrored = false) {
  const way = mirrored ? -1 : 1;
  boards.steer(id, 0, 0);
  const from = boards.cursor ?? 0;
  const [x, y] = [(cell % 8) - (from % 8), Math.floor(cell / 8) - Math.floor(from / 8)];
  for (let i = 0; i < Math.abs(x); i++) boards.steer(id, Math.sign(x) * way, 0);
  for (let i = 0; i < Math.abs(y); i++) boards.steer(id, 0, Math.sign(y) * way);
}

const move = (from: number, to: number): Move => ({ from, to });

describe('boards', () => {
  test('there is one for every game at the hub', () => {
    expect(new Boards().views.map(({ game }) => game).sort()).toEqual([...GAMES].sort());
  });

  test('another board comes without the pieces of the last one', () => {
    const { boards, at } = sitAt('checkers');
    expect(boards.views[at]?.game).toBe('checkers');
    boards.set(at, { ...emptyTable('connectFour'), seats: [ANN, BEN], moves: [] });
    expect(boards.playOf(ANN)).toMatchObject({ game: 'connectFour', turn: 'mine' });
    expect(boards.views[at]?.match?.position.cells).toMatch(/^\.{42}$/);
  });

  test('nobody plays before there are two', () => {
    const { boards } = sitAt('chess', [], { seats: [ANN, null], moves: null });
    expect(boards.playOf(ANN)).toMatchObject({ turn: null, outcome: null, other: null });
    expect(boards.playOf(BEN)).toBeNull();
  });

  test('picks a piece and puts it down with keys, from either side', () => {
    const { boards, at } = sitAt('chess');
    goTo(boards, ANN, 12);
    expect(boards.pick(ANN, true)).toBeNull();
    expect(boards.holds).toBe(true);
    goTo(boards, ANN, 28);
    expect(boards.pick(ANN, true)).toEqual({ move: move(12, 28), at: 0 });

    boards.played(at, move(12, 28), 0);
    boards.refresh(BEN);
    expect(boards.playOf(BEN)?.turn).toBe('mine');
    goTo(boards, BEN, 52, true);
    boards.pick(BEN, true);
    goTo(boards, BEN, 36, true);
    expect(boards.pick(BEN, true)).toEqual({ move: move(52, 36), at: 1 });
  });

  test('nothing is picked while it is the turn of the other one, or from what is theirs', () => {
    const { boards } = sitAt('chess');
    goTo(boards, BEN, 52, true);
    expect(boards.pick(BEN, true)).toBeNull();
    expect(boards.holds).toBe(false);
    goTo(boards, ANN, 52);
    boards.pick(ANN, true);
    expect(boards.holds).toBe(false);
  });

  test('asks what a pawn becomes', () => {
    const moves = [move(8, 24), move(49, 33), move(24, 33), move(48, 40), move(33, 40), move(62, 45), move(40, 48)];
    const { boards } = sitAt('chess', [...moves, move(45, 62)]);
    goTo(boards, ANN, 48);
    boards.pick(ANN, true);
    goTo(boards, ANN, 57);
    expect(boards.pick(ANN, true)).toBeNull();
    expect(boards.playOf(ANN)?.promotes).toBe('q');
    boards.steer(ANN, 1, 0);
    expect(boards.playOf(ANN)?.promotes).toBe('r');
    expect(boards.pick(ANN, true)).toEqual({ move: { from: 48, to: 57, into: 'r' }, at: 8 });
    expect(boards.playOf(ANN)?.promotes).toBeNull();
  });

  test('goes over the columns of connect four, past those that are full', () => {
    const full = [3, 10, 17, 24, 31, 38].map((to): Move => ({ from: null, to }));
    const { boards } = sitAt('connectFour', full);
    boards.steer(ANN, -1, 0);
    const first = boards.cursor;
    boards.steer(ANN, 1, 0);
    expect([first, boards.cursor]).not.toContain(3);
    expect(boards.pick(ANN, true)).toMatchObject({ move: { from: null }, at: 6 });
  });

  test('says how it ended to both', () => {
    const { boards } = sitAt('chess', [], { ended: { winner: 0, how: 'gaveUp' } });
    expect(boards.playOf(ANN)?.outcome).toEqual({ result: 'won', how: 'gaveUp' });
    expect(boards.playOf(BEN)?.outcome).toEqual({ result: 'lost', how: 'gaveUp' });
  });
});
