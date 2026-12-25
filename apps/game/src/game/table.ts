import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { createRandom, isDark, RULES, TABLE, type GameName } from '@campfire/shared';

import { bench, box, DEEP, plankColor } from './carpentry';
import { WOOD } from './decks';
import { painted } from './painted';
import type { Air } from './scatter';
import { snowy } from './settled';
import { makeOutline, outlined, toon } from './toon';

/** How thick the top of a table is, and the board on it, in metres. */
const TOP = 0.05;
const THICK = 0.022;
const PLANKS_ACROSS = 5;
/** How high the board is that pieces stand on. */
export const BOARD_TOP = TABLE.height + THICK;

/** How wide a cell of each game is, in metres. */
export const CELLS: Record<GameName, number> = { ticTacToe: 0.18, connectFour: 0.092, checkers: 0.088, chess: 0.088 };
/** What discs fall into: how thick it is, how far around the outer ones it goes, and how high its feet are, in metres. */
export const RACK = { thick: 0.045, edge: 0.022, feet: 0.05, hole: 0.4 };

const COLORS = {
  light: '#ecd2a0',
  dark: '#a8714a',
  edge: '#7d4f36',
  rack: '#4f86a8',
  feet: '#3f6d8a',
  lantern: '#4a3f4c',
};
/** The lines around small things. */
export const fineLine = makeOutline(0.005);

const sizeOf = (game: GameName) => {
  const { columns, rows } = RULES[game];
  return { width: columns * CELLS[game], depth: rows * CELLS[game] };
};

/** Wood in two colors, or tiles with a gap between them. */
function flatBoard(game: GameName) {
  const { columns, rows } = RULES[game];
  const cell = CELLS[game];
  const { width, depth } = sizeOf(game);
  const isTiled = game === 'ticTacToe';
  const edge = box([width + 0.05, THICK, depth + 0.05], [0, TABLE.height + THICK / 2 - 0.002, 0], COLORS.edge);
  const squares = Array.from({ length: columns * rows }, (_, i) => {
    const [x, z] = [((i % columns) - (columns - 1) / 2) * cell, ((rows - 1) / 2 - Math.floor(i / columns)) * cell];
    const size = isTiled ? cell - 0.012 : cell;
    return box([size, 0.004, size], [x, BOARD_TOP - 0.002, z], isTiled || !isDark(i) ? COLORS.light : COLORS.dark);
  });
  return { edge: [edge], squares };
}

/** A wall with holes that stands between the two, with room for the discs in it. */
function rack(game: GameName) {
  const { columns, rows } = RULES[game];
  const cell = CELLS[game];
  const { width, depth: height } = sizeOf(game);
  const [half, bottom] = [width / 2 + RACK.edge, TABLE.height + RACK.feet];
  const top = bottom + height + RACK.edge;
  const wall = new THREE.Shape();
  const corner = 0.03;
  wall.moveTo(-half, bottom - RACK.edge);
  wall.lineTo(half, bottom - RACK.edge);
  wall.lineTo(half, top - corner);
  wall.quadraticCurveTo(half, top, half - corner, top);
  wall.lineTo(-half + corner, top);
  wall.quadraticCurveTo(-half, top, -half, top - corner);
  wall.closePath();
  for (let i = 0; i < columns * rows; i++) {
    const [x, y] = [((i % columns) - (columns - 1) / 2) * cell, bottom + (Math.floor(i / columns) + 0.5) * cell];
    wall.holes.push(new THREE.Path().absarc(x, y, cell * RACK.hole, 0, Math.PI * 2, true));
  }
  // Two thin walls, with the discs between them
  const thin = 0.008;
  const walls = [-1, 1].map((side) =>
    new THREE.ExtrudeGeometry(wall, { depth: thin, bevelEnabled: false, curveSegments: 10 }).translate(
      0,
      0,
      side * (RACK.thick / 2 - thin / 2) - thin / 2,
    ),
  );
  const feet = [-1, 1].map((side) =>
    box([0.035, RACK.feet + 0.06, 0.2], [side * (half + 0.012), TABLE.height + (RACK.feet + 0.06) / 2, 0], COLORS.feet),
  );
  return { walls, feet };
}

/** Where the lantern of a table stands, next to the board, and the middle of its glass above that, in metres. */
export const LANTERN = { across: 0.42, glass: 0.052 };

/** A little lantern, for playing at night. Its glass shines by itself. */
export function makeLantern() {
  const tube = (top: number, bottom: number, from: number, to: number) =>
    painted(
      new THREE.CylinderGeometry(top, bottom, to - from, 12).translate(0, (from + to) / 2, 0).toNonIndexed(),
      COLORS.lantern,
    );
  const bars = Array.from({ length: 4 }, (_, i) => {
    const turn = ((i + 0.5) * Math.PI) / 2;
    return tube(0.002, 0.002, 0.018, 0.088).translate(Math.cos(turn) * 0.024, 0, Math.sin(turn) * 0.024);
  });
  const ring = painted(
    new THREE.TorusGeometry(0.011, 0.0025, 6, 14).translate(0, 0.118, 0).toNonIndexed(),
    COLORS.lantern,
  );
  const shape = mergeGeometries([tube(0.027, 0.03, 0, 0.018), tube(0.01, 0.031, 0.088, 0.108), ...bars, ring]);
  const lantern = outlined(shape, toon({ vertexColors: true }), fineLine, true);
  lantern.position.set(LANTERN.across, TABLE.height, 0);
  return lantern;
}

/** What a game is played on, for putting it on a table. */
export function makeBoard(game: GameName) {
  const group = new THREE.Group();
  const wood = toon({ vertexColors: true });
  if (game === 'connectFour') {
    const { walls, feet } = rack(game);
    const blue = toon({ color: COLORS.rack });
    group.add(
      ...walls.map((wall) => outlined(wall, blue, fineLine, true)),
      outlined(mergeGeometries(feet), wood, fineLine, true),
    );
    return group;
  }
  const { edge, squares } = flatBoard(game);
  const board = new THREE.Mesh(mergeGeometries(squares), wood);
  board.receiveShadow = true;
  group.add(outlined(mergeGeometries(edge), wood, fineLine, true), board);
  return group;
}

/** A table with a bench for each of the two, for any game. `index` counts them, for no two to be the same. */
export function makeTable(_air: Air, index: number) {
  const random = createRandom(70 + index);
  const { half, depth, height, bench: seat } = TABLE;
  const wide = (depth * 2) / PLANKS_ACROSS;
  const top = Array.from({ length: PLANKS_ACROSS }, (_, i) =>
    box(
      [half * 2 - random() * 0.03, TOP, wide - 0.012],
      [(random() - 0.5) * 0.015, height - TOP / 2, -depth + (i + 0.5) * wide],
      plankColor(random),
    ),
  );
  const legs = [-1, 1].flatMap((side) => {
    const x = side * (half - 0.14);
    const leg = height - TOP;
    return [
      box([0.07, 0.07, depth * 2 - 0.12], [x, leg - 0.035, 0], WOOD.dark),
      box([0.08, leg + DEEP, 0.1], [x, (leg - DEEP) / 2, 0.16], WOOD.dark),
      box([0.08, leg + DEEP, 0.1], [x, (leg - DEEP) / 2, -0.16], WOOD.dark),
    ];
  });
  const deep = (seat.to - seat.from) / 2;
  const benches = [1, -1].flatMap((side) =>
    bench(
      random,
      { half: half - 0.02, depth: deep, height: seat.height, from: -DEEP },
      (side * (seat.from + seat.to)) / 2,
    ),
  );

  const group = new THREE.Group();
  const wood = toon({ vertexColors: true });
  // Nobody would play on a board under snow, but it stays on the benches
  group.add(outlined(mergeGeometries([...top, ...legs]), wood));
  group.add(outlined(mergeGeometries(benches), snowy(toon({ vertexColors: true }))));
  group.add(makeLantern());
  return group;
}
