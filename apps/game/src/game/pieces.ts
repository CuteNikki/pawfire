import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

import { sideOf, type GameName, type Side } from '@campfire/shared';

import { castShadows } from './casters';
import { painted } from './painted';
import { CELLS, fineLine, makeBoard, RACK } from './table';
import { outlined, toon } from './toon';

/** Those of whoever begins, and those of the other one. */
const COLORS: Record<GameName, readonly [string, string]> = {
  ticTacToe: ['#e2674a', '#4f93a8'],
  connectFour: ['#e2674a', '#f4c04a'],
  checkers: ['#f7e8c8', '#6d3b45'],
  chess: ['#f7e8c8', '#6d3b45'],
};
const GOLD = '#f2b63d';
/** How far a horse looks at the other side, rather than along the board, in radians. */
const ASIDE = 0.4;

type Outline = readonly (readonly [radius: number, height: number])[];
const turned = (outline: Outline, sides = 20) =>
  new THREE.LatheGeometry(
    outline.map(([radius, height]) => new THREE.Vector2(radius, height)),
    sides,
  );

/** What the chess pieces stand on, up to where they get thin. */
const FOOT: Outline = [
  [0, 0],
  [0.031, 0],
  [0.032, 0.008],
  [0.026, 0.014],
  [0.022, 0.02],
];
const ball = (radius: number, height: number) => new THREE.SphereGeometry(radius, 14, 10).translate(0, height, 0);
const block = (x: number, y: number, z: number, height: number) =>
  new THREE.BoxGeometry(x, y, z).translate(0, height, 0);

/** The head of a horse from the side, looking to the right. */
function horse() {
  const head = new THREE.Shape();
  const spots = [
    [-0.02, 0.018],
    [-0.025, 0.045],
    [-0.018, 0.072],
    [-0.006, 0.084],
    [-0.002, 0.095],
    [0.006, 0.084],
    [0.018, 0.073],
    [0.031, 0.058],
    [0.029, 0.048],
    [0.02, 0.047],
    [0.009, 0.051],
    [0.013, 0.036],
    [0.02, 0.018],
  ] as const;
  for (const [i, [x, y]] of spots.entries()) {
    if (i) head.lineTo(x, y);
    else head.moveTo(x, y);
  }
  return new THREE.ExtrudeGeometry(head, {
    depth: 0.014,
    bevelEnabled: true,
    bevelSize: 0.004,
    bevelThickness: 0.005,
    bevelSegments: 2,
  }).translate(0, 0, -0.007);
}

const SHAPES: Record<string, () => THREE.BufferGeometry[]> = {
  p: () => [turned([...FOOT, [0.011, 0.036], [0.017, 0.041], [0.009, 0.045], [0, 0.046]]), ball(0.0155, 0.056)],
  r: () => [
    turned([...FOOT, [0.017, 0.052], [0.024, 0.056], [0.024, 0.064], [0, 0.064]]),
    ...Array.from({ length: 4 }, (_, i) =>
      new THREE.BoxGeometry(0.013, 0.012, 0.011).translate(0, 0.069, 0.018).rotateY((i * Math.PI) / 2),
    ),
  ],
  n: () => [turned([...FOOT, [0, 0.021]]), horse()],
  b: () => [
    turned([...FOOT, [0.011, 0.05], [0.019, 0.055], [0.011, 0.06], [0.0165, 0.07], [0.013, 0.082], [0, 0.093]]),
    ball(0.005, 0.095),
  ],
  q: () => [
    turned([...FOOT, [0.012, 0.062], [0.021, 0.067], [0.013, 0.072], [0.021, 0.094], [0.013, 0.097], [0, 0.1]]),
    ...Array.from({ length: 6 }, (_, i) =>
      new THREE.SphereGeometry(0.0055, 8, 6).translate(0.02, 0.098, 0).rotateY((i * Math.PI) / 3),
    ),
    ball(0.0075, 0.106),
  ],
  k: () => [
    turned([...FOOT, [0.013, 0.066], [0.022, 0.071], [0.014, 0.076], [0.021, 0.098], [0.012, 0.104], [0, 0.106]]),
    block(0.009, 0.03, 0.008, 0.119),
    block(0.027, 0.009, 0.008, 0.121),
  ],
};

/** A disc with a rim, as thick as `high`. */
const disc = (radius: number, high: number) =>
  turned(
    [
      [0, 0],
      [radius * 0.94, 0],
      [radius, high * 0.2],
      [radius, high * 0.8],
      [radius * 0.94, high],
      [radius * 0.74, high],
      [radius * 0.7, high * 0.82],
      [0, high * 0.82],
    ],
    28,
  );

function crown() {
  const spikes = Array.from({ length: 5 }, (_, i) =>
    new THREE.ConeGeometry(0.0055, 0.014, 6).translate(0.0125, 0.012, 0).rotateY((i * Math.PI * 2) / 5),
  );
  return [new THREE.CylinderGeometry(0.0155, 0.014, 0.008, 14).translate(0, 0.003, 0), ...spikes];
}

/** A piece by its letter, for one side of a game, standing at 0. */
function shapeOf(game: GameName, piece: string, side: Side) {
  const cell = CELLS[game];
  const color = COLORS[game][side];
  const colored = (parts: THREE.BufferGeometry[], name: string) =>
    parts.map((part) => {
      const plain = part.index ? part.toNonIndexed() : part;
      plain.deleteAttribute('uv');
      return painted(plain, name);
    });
  switch (game) {
    case 'ticTacToe': {
      const size = cell * 0.3;
      if (side)
        return colored(
          [new THREE.TorusGeometry(size * 0.92, 0.017, 10, 28).rotateX(Math.PI / 2).translate(0, 0.017, 0)],
          color,
        );
      return colored(
        [-1, 1].map((way) =>
          new THREE.CapsuleGeometry(0.0165, size * 2.1, 4, 10)
            .rotateX(Math.PI / 2)
            .rotateY((way * Math.PI) / 4)
            .translate(0, 0.017, 0),
        ),
        color,
      );
    }
    case 'connectFour': {
      const high = RACK.thick - 0.02;
      return colored(
        [
          disc(cell * 0.46, high)
            .translate(0, -high / 2, 0)
            .rotateX(Math.PI / 2),
        ],
        color,
      );
    }
    case 'checkers': {
      const high = 0.02;
      if (piece.toLowerCase() !== 'k') return colored([disc(cell * 0.4, high)], color);
      return [
        ...colored([disc(cell * 0.4, high), disc(cell * 0.4, high).translate(0, high, 0)], color),
        ...colored(
          crown().map((part) => part.translate(0, high * 1.85, 0)),
          GOLD,
        ),
      ];
    }
    case 'chess': {
      const parts = SHAPES[piece.toLowerCase()]?.() ?? [];
      // Horses are seen from the side, as nobody could tell them apart from behind
      for (const part of parts) part.rotateY(side ? Math.PI + ASIDE : ASIDE);
      return colored(parts, color);
    }
  }
}

/** Makes boards and pieces, those of the same kind out of one shape. */
export class PieceMaker {
  private shapes = new Map<string, THREE.Mesh>();
  private boards = new Map<GameName, THREE.Group>();
  private wood = toon({ vertexColors: true });
  private glass = toon({ vertexColors: true, transparent: true, opacity: 0.5 });

  make(game: GameName, piece: string) {
    const key = `${game} ${piece}`;
    let made = this.shapes.get(key);
    if (!made) {
      made = outlined(mergeGeometries(shapeOf(game, piece, sideOf(piece) ?? 0)), this.wood, fineLine, true);
      made.castShadow = false;
      this.shapes.set(key, made);
    }
    return made.clone();
  }

  makeBoard(game: GameName) {
    const made = this.boards.get(game) ?? makeBoard(game);
    this.boards.set(game, made);
    const copy = made.clone();
    // What its shadow is drawn with isn't copied along
    copy.traverse((part) => part instanceof THREE.Mesh && part.castShadow && castShadows(part));
    return copy;
  }

  /** Where it could go, for one's own eyes. */
  makeGhost(game: GameName, piece: string) {
    const mesh = this.make(game, piece);
    mesh.clear();
    mesh.material = this.glass;
    return mesh;
  }

  dispose() {
    for (const board of this.boards.values()) {
      board.traverse((part) => {
        if (!(part instanceof THREE.Mesh)) return;
        part.geometry.dispose();
        for (const material of [part.material].flat()) material.dispose();
      });
    }
    for (const mesh of this.shapes.values()) {
      mesh.geometry.dispose();
      for (const line of mesh.children) if (line instanceof THREE.Mesh) line.geometry.dispose();
    }
    this.wood.dispose();
    this.glass.dispose();
  }
}
