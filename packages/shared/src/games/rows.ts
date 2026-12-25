import { changed, EMPTY, lettered, otherSide, sideOf, type GameRules, type Move, type Position } from './board';

const DIRECTIONS = [
  [1, 0],
  [0, 1],
  [1, 1],
  [1, -1],
] as const;

/** All the ways to have so many in a row. */
function linesOf(columns: number, rows: number, length: number) {
  const lines: number[][] = [];
  for (let row = 0; row < rows; row++) {
    for (let column = 0; column < columns; column++) {
      for (const [dx, dy] of DIRECTIONS) {
        const [lastX, lastY] = [column + dx * (length - 1), row + dy * (length - 1)];
        if (lastX >= columns || lastY >= rows || lastY < 0) continue;
        lines.push(Array.from({ length }, (_, i) => (row + dy * i) * columns + column + dx * i));
      }
    }
  }
  return lines;
}

/** A game of getting so many in a row. In some the pieces fall down to the lowest free cell. */
function inARow(columns: number, rows: number, length: number, falls: boolean): GameRules {
  const lines = linesOf(columns, rows, length);
  const won = ({ cells }: Position) =>
    lines.filter(([first = 0, ...rest]) => {
      const side = sideOf(cells[first]);
      return side !== null && rest.every((cell) => sideOf(cells[cell]) === side);
    });
  const isFree = (cells: string, cell: number) =>
    cells[cell] === EMPTY && (!falls || cell < columns || cells[cell - columns] !== EMPTY);
  const moves = (position: Position): Move[] =>
    won(position).length
      ? []
      : [...position.cells].flatMap((_, to) => (isFree(position.cells, to) ? [{ from: null, to }] : []));
  return {
    columns,
    rows,
    start: { cells: EMPTY.repeat(columns * rows), turn: 0 },
    moves,
    play: ({ cells, turn }, { to }) => ({
      cells: changed(cells, { [to]: lettered('o', turn) }),
      turn: otherSide(turn),
    }),
    result: (position) => {
      const [line] = won(position);
      if (line) return sideOf(position.cells[line[0] ?? 0]);
      return position.cells.includes(EMPTY) ? null : 'draw';
    },
    marked: (position) => [...new Set(won(position).flat())],
  };
}

export const TIC_TAC_TOE = inARow(3, 3, 3, false);
export const CONNECT_FOUR = inARow(7, 6, 4, true);
