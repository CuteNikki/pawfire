import * as THREE from 'three';

import type { Board, Prop } from '@campfire/shared';

import { WOOD } from './decks';
import { snowy } from './settled';
import { drawn, outlined, toon } from './toon';

/** Its boards, in metres, and how many pixels a metre of writing has. */
const BOARD = { height: 0.44, thick: 0.09, apart: 0.5, highest: 1.2 };
const PIXELS = 400;
const LETTERS = 104;
const FONT = `600 ${LETTERS}px "Fredoka Variable", sans-serif`;
/** Around the writing, between it and the arrow, and how wide the arrow is, in pixels. */
const ROOM = { edge: 32, gap: 30, arrow: 88 };

function measure(text: string) {
  const context = document.createElement('canvas').getContext('2d');
  if (!context) return text.length * LETTERS * 0.55;
  context.font = FONT;
  return context.measureText(text).width;
}

/** How far each arrow is turned, in radians. */
const TURNED: Record<Board['way'], number> = { left: -Math.PI / 2, ahead: 0, right: Math.PI / 2 };
const ARROW = [
  [0, -53],
  [44, -1],
  [14, -1],
  [14, 53],
  [-14, 53],
  [-14, -1],
  [-44, -1],
] as const;

/** A board that says where a way leads, with an arrow on the side it points to. */
function makeBoard({ name, way }: Board) {
  const letters = measure(name);
  const [width, height] = [ROOM.edge * 2 + letters + ROOM.gap + ROOM.arrow, (BOARD.height - 0.06) * PIXELS];
  const board = outlined(
    new THREE.BoxGeometry(width / PIXELS + 0.08, BOARD.height, BOARD.thick),
    snowy(toon({ color: WOOD.light })),
  );
  const writing = new THREE.Mesh(
    new THREE.PlaneGeometry(width / PIXELS, height / PIXELS),
    toon({
      transparent: true,
      map: drawn(Math.round(width), Math.round(height), (context) => {
        context.fillStyle = '#4a2f20';
        context.font = FONT;
        context.textBaseline = 'middle';
        const isLeft = way === 'left';
        context.fillText(name, ROOM.edge + (isLeft ? ROOM.arrow + ROOM.gap : 0), height / 2 + 6);
        context.translate(ROOM.edge + ROOM.arrow / 2 + (isLeft ? 0 : letters + ROOM.gap), height / 2);
        context.rotate(TURNED[way]);
        context.beginPath();
        for (const [x, y] of ARROW) context.lineTo(x, y);
        context.fill();
      }),
    }),
  );
  // Read from the camp, on the side facing it
  writing.position.z = -BOARD.thick / 2 - 0.002;
  writing.rotation.y = Math.PI;
  board.add(writing);
  return board;
}

/** A post at the beginning of a way, with a board for each place it leads to. */
export function makeSign({ boards = [] }: Prop) {
  const group = new THREE.Group();
  const top = BOARD.highest + (boards.length - 1) * BOARD.apart;
  const height = top + BOARD.height / 2 + 0.6;
  const post = outlined(new THREE.CylinderGeometry(0.07, 0.08, height, 8), snowy(toon({ color: WOOD.dark })));
  post.position.y = top + BOARD.height / 2 + 0.06 - height / 2;
  group.add(post);
  boards.forEach((one, i) => {
    const board = makeBoard(one);
    board.position.set(0, top - i * BOARD.apart, -BOARD.thick);
    // Nailed on by hand
    board.rotation.z = i % 2 ? -0.05 : 0.03;
    group.add(board);
  });
  return group;
}
