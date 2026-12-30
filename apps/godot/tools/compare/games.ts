// Whole board games with random moves, and what can be done after each of them, for tests/games.gd
import { picker, shared, write } from './write';

const { pick } = picker(11);
const GAMES_OF = { ticTacToe: 60, connectFour: 40, checkers: 30, chess: 30 } as const;
const matches = [];
for (const game of shared.GAMES) {
  for (let i = 0; i < GAMES_OF[game]; i++) {
    const match = new shared.Match(game);
    const steps = [];
    while (match.result === null) {
      const options = match.options.map(({ from, to, into }) => [from, to, into ?? null]);
      const takes = match.options.filter(({ to }) => match.position.cells[to] !== shared.EMPTY);
      // Takes things often, or a game of chess never ends
      const move = takes.length && Math.random() < 0.4 ? pick(takes) : pick(match.options);
      match.play(move);
      steps.push({
        options,
        move,
        position: match.position,
        marked: match.rules.marked(match.position),
        result: match.result,
      });
    }
    matches.push({ game, steps });
  }
}
/** Positions with castling, taking in passing and new queens, and how many ways there are from them. */
const START = shared.RULES.chess.start;
const board = (fen: string) =>
  fen
    .split('/')
    .reverse()
    .map((row) => row.replace(/\d/g, (free) => '.'.repeat(Number(free))))
    .join('');
const deep = (position: typeof START, depth: number): number =>
  depth === 0
    ? 1
    : shared.RULES.chess
        .moves(position)
        .reduce((sum, move) => sum + deep(shared.RULES.chess.play(position, move), depth - 1), 0);
const counts = [
  { position: START, depth: 3 },
  { position: { ...START, cells: board('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R') }, depth: 2 },
  { position: { ...START, castles: '', cells: board('8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8') }, depth: 4 },
  {
    position: { ...START, castles: 'kq', cells: board('r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1') },
    depth: 3,
  },
].map(({ position, depth }) => ({ position, depth, count: deep(position, depth) }));
await write('games', { matches, counts });
