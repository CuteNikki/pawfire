import type { GameRules, Move, Position, Side } from './board';
import { CHECKERS } from './checkers';
import { CHESS } from './chess';
import { CONNECT_FOUR, TIC_TAC_TOE } from './rows';

export const GAMES = ['ticTacToe', 'connectFour', 'checkers', 'chess'] as const;
export type GameName = (typeof GAMES)[number];
export const isGame = (value: unknown): value is GameName => (GAMES as readonly unknown[]).includes(value);

export const GAME_NAMES: Record<GameName, string> = {
  ticTacToe: 'Tic-tac-toe',
  connectFour: 'Connect four',
  checkers: 'Checkers',
  chess: 'Chess',
};

export const RULES: Record<GameName, GameRules> = {
  ticTacToe: TIC_TAC_TOE,
  connectFour: CONNECT_FOUR,
  checkers: CHECKERS,
  chess: CHESS,
};

/** The same position for the third time is a draw. */
const AGAIN = 3;

export const isSameMove = (a: Move, b: Move) => a.from === b.from && a.to === b.to && a.into === b.into;

/** One game from its beginning. The server and everyone who watches have the same one, by playing the same moves. */
export class Match {
  readonly rules: GameRules;
  position: Position;
  readonly moves: Move[] = [];
  /** Who has won, or null while it goes on. */
  result: Side | 'draw' | null = null;
  /** What can be done now. */
  options: readonly Move[];
  private seen = new Map<string, number>();

  constructor(
    readonly game: GameName,
    moves: readonly Move[] = [],
  ) {
    this.rules = RULES[game];
    this.position = this.rules.start;
    this.options = this.rules.moves(this.position);
    this.count();
    for (const move of moves) this.play(move);
  }

  /** Whether that was possible. */
  play(move: Move) {
    const option = this.options.find((one) => isSameMove(one, move));
    if (!option || this.result !== null) return false;
    this.position = this.rules.play(this.position, option);
    this.moves.push(option);
    this.result = this.rules.result(this.position) ?? (this.count() >= AGAIN ? 'draw' : null);
    this.options = this.result === null ? this.rules.moves(this.position) : [];
    return true;
  }

  /** How often it has been like this. */
  private count() {
    // Where pieces only ever get more, nothing comes back
    if (this.position.quiet === undefined) return 0;
    const { cells, turn, castles, skipped, chain } = this.position;
    const key = [cells, turn, castles, skipped, chain].join(' ');
    const times = (this.seen.get(key) ?? 0) + 1;
    this.seen.set(key, times);
    return times;
  }
}
