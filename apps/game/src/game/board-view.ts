import * as THREE from 'three';

import {
  EMPTY,
  firstGame,
  lettered,
  Match,
  RULES,
  TABLE,
  type GameName,
  type Move,
  type Prop,
  type Seat,
  type TableState,
} from '@campfire/shared';

import { PieceMaker } from './pieces';
import { BOARD_TOP, CELLS, RACK } from './table';

/** How long a piece is on its way, in seconds, and how high it's lifted over the others, in metres. */
const MOVES = { seconds: 0.42, high: 0.09 };
/** How far above its place a new one starts, how fast it falls, and how much of that is left after it bounced. */
const FALLS = { above: 0.16, gravity: 5.5, bounces: 0.22 };
/** How long one takes to be gone, in seconds. */
const GOES = 0.28;
/** How high the piece in someone's paw is, in metres. */
const HELD = 0.035;
/** How those that won hop, or a king in danger trembles. */
const HOPS = { high: 0.03, speed: 7, apart: 0.7 };

/** How long another board takes to be there, in seconds, how big it is at first, and how much too big it gets. */
const GROWS = 0.3;
const GROWN = 0.6;
const BULGE = 0.05;

const TINTS = {
  /** From where to where the last one went. */
  last: { color: '#f4c04a', opacity: 0.38 },
  marked: { color: '#e2674a', opacity: 0.6 },
  won: { color: '#ffd75e', opacity: 0.7 },
  cursor: { color: '#ffffff', opacity: 0.35 },
  picked: { color: '#7cc36a', opacity: 0.65 },
  target: { color: '#4f9e48', opacity: 0.8 },
} as const;
type Tint = keyof typeof TINTS;

/** How the camera looks at a board, in radians from above the horizon, and how much more than the board it shows. */
const VIEW = { flat: 0.95, rack: 0.42, around: 1.2 };

interface Piece {
  mesh: THREE.Mesh;
  letter: string;
  cell: number;
  /** On its way from there, for so many seconds by now. */
  from: THREE.Vector3 | null;
  time: number;
  /** Falling down to its place, as far above it and as fast as this. */
  above: number;
  speed: number;
}

/** What a player sees of their own choice. */
export interface Choice {
  cursor: number | null;
  picked: number | null;
  targets: readonly number[];
}
const NO_CHOICE: Choice = { cursor: null, picked: null, targets: [] };

/** The pieces on one table, which everyone sees, and what a player can do with them. */
export class BoardView {
  readonly root = new THREE.Group();
  game: GameName;
  state: TableState | null = null;
  match: Match | null = null;
  /** Hears when a piece is put down, and whether it takes another one. */
  onPiece: (at: THREE.Vector3, takes: boolean) => void = () => {};
  /** What it's played on, and for how long that has been there, in seconds. */
  private top: THREE.Object3D;
  private changed = Infinity;
  /** The pieces, turned to the side of whoever began. */
  private board = new THREE.Group();
  private pieces: Piece[] = [];
  /** The cells to look at: those that won, or a king in danger. */
  marked: readonly number[] = [];
  private gone: { mesh: THREE.Mesh; time: number }[] = [];
  private tints: THREE.Mesh<THREE.BufferGeometry, THREE.MeshBasicMaterial>[] = [];
  private shapes: { square: THREE.BufferGeometry; dot: THREE.BufferGeometry; ring: THREE.BufferGeometry };
  private ghost: THREE.Mesh | null = null;
  private choice = NO_CHOICE;
  private time = 0;
  private plane = new THREE.Plane();
  private normal = new THREE.Vector3();

  constructor(
    readonly table: Prop,
    private maker: PieceMaker,
  ) {
    this.game = firstGame(table);
    const { x, y, z, rotation } = table;
    this.root.position.set(x, y, z);
    this.root.rotation.y = rotation;
    this.root.add(this.board);
    this.root.updateMatrixWorld(true);
    this.shapes = this.makeShapes();
    this.top = this.maker.makeBoard(this.game);
    this.root.add(this.top);
  }

  /** What cells are marked with. */
  private makeShapes() {
    const cell = CELLS[this.game];
    return this.stands
      ? {
          square: new THREE.CircleGeometry(cell * 0.44, 24),
          dot: new THREE.RingGeometry(cell * 0.3, cell * 0.42, 24),
          ring: new THREE.RingGeometry(cell * 0.36, cell * 0.47, 28),
        }
      : {
          square: new THREE.PlaneGeometry(cell * 0.97, cell * 0.97).rotateX(-Math.PI / 2),
          dot: new THREE.CircleGeometry(cell * 0.17, 18).rotateX(-Math.PI / 2),
          ring: new THREE.RingGeometry(cell * 0.38, cell * 0.47, 28).rotateX(-Math.PI / 2),
        };
  }

  /** Puts another board on the table. The pieces of the last one go along with it. */
  private change(game: GameName) {
    this.game = game;
    this.match = null;
    for (const { mesh } of [...this.pieces, ...this.gone]) mesh.removeFromParent();
    this.pieces = [];
    this.gone = [];
    for (const shape of Object.values(this.shapes)) shape.dispose();
    this.shapes = this.makeShapes();
    this.top.removeFromParent();
    this.top = this.maker.makeBoard(game);
    this.root.add(this.top);
    this.changed = 0;
  }

  /** The middle of the board, in the world. */
  get middle() {
    const { x, y, z } = this.root.position;
    return new THREE.Vector3(x, y + BOARD_TOP, z);
  }

  /** Whether it's one that stands between the two. */
  get stands() {
    return this.game === 'connectFour';
  }

  /** What's going on there now. */
  set(state: TableState) {
    const before = this.state;
    if (state.game !== this.game) this.change(state.game);
    this.state = state;
    const isSame = this.match && state.moves && before?.moves && before.first === state.first;
    const known = this.match?.moves.length ?? 0;
    if (!state.moves) this.match = null;
    else if (!isSame || state.moves.length !== known) this.match = new Match(this.game, state.moves);
    this.board.rotation.y = state.first ? Math.PI : 0;
    this.board.updateMatrixWorld(true);
    this.lay(null);
  }

  played(move: Move, until: number) {
    if (!this.state || !this.match?.play(move)) return;
    this.state = { ...this.state, moves: this.match.moves, until };
    this.lay(move);
  }

  /** The middle of a cell, where pieces stand, as the board sees it. */
  private spotOf(cell: number) {
    const { columns, rows } = RULES[this.game];
    const size = CELLS[this.game];
    const x = ((cell % columns) - (columns - 1) / 2) * size;
    const row = Math.floor(cell / columns);
    if (this.stands) return new THREE.Vector3(x, TABLE.height + RACK.feet + (row + 0.5) * size, 0);
    return new THREE.Vector3(x, BOARD_TOP, ((rows - 1) / 2 - row) * size);
  }

  /** Puts all pieces where they are now, with the same ones going there from where they were. */
  private lay(move: Move | null) {
    const cells = this.match?.position.cells ?? '';
    const { columns } = RULES[this.game];
    this.marked = this.match?.rules.marked(this.match.position) ?? [];
    const wanted = [...cells].flatMap((letter, cell) => (letter === EMPTY ? [] : [{ letter, cell }]));
    const free = new Set(this.pieces);
    const place = (find: (piece: Piece) => boolean) => {
      const found = [...free].find(find);
      if (found) free.delete(found);
      return found;
    };
    const next: Piece[] = [];
    const left = wanted.filter(({ letter, cell }) => {
      const stays = place((piece) => piece.cell === cell && piece.letter === letter);
      if (stays) next.push(stays);
      return !stays;
    });
    let isNew = false;
    for (const { letter, cell } of left) {
      const side = letter === lettered(letter, 0);
      // What became a king or a queen is still the one that moved there
      const moved =
        place((piece) => piece.cell === move?.from && move?.to === cell) ??
        place((piece) => piece.letter === letter && move !== null);
      if (moved && moved.letter !== letter) {
        this.board.remove(moved.mesh);
        moved.mesh = this.maker.make(this.game, letter);
        moved.letter = letter;
        this.board.add(moved.mesh);
      }
      if (moved) {
        next.push({ ...moved, cell, from: moved.mesh.position.clone(), time: 0 });
        continue;
      }
      const mesh = this.maker.make(this.game, letter);
      this.board.add(mesh);
      isNew = true;
      const { y } = this.spotOf(cell);
      const top = this.stands ? this.spotOf(this.match?.position.cells.length ?? 0).y - y : FALLS.above;
      // All at once at the beginning, one row after the other
      const wave = move ? 0 : (Math.floor(cell / columns) + (cell % columns)) * 0.012 * (side ? 1 : 0.8);
      next.push({ mesh, letter, cell, from: null, time: 0, above: top + wave, speed: 0 });
    }
    for (const { mesh } of free) this.gone.push({ mesh, time: 0 });
    this.pieces = next;
    if (move && !isNew) this.takes = free.size > 0;
    this.show(this.choice);
  }
  /** Whether the piece on its way takes another one. */
  private takes = false;

  /** Shows what the player could do, or nothing. */
  show(choice: Choice | null) {
    this.choice = choice ?? NO_CHOICE;
    const { cursor, picked, targets } = this.choice;
    const { match } = this;
    const shown: { cell: number; tint: Tint; shape: keyof BoardView['shapes'] }[] = [];
    const add = (cell: number | null | undefined, tint: Tint, shape: keyof BoardView['shapes'] = 'square') => {
      if (cell !== null && cell !== undefined) shown.push({ cell, tint, shape });
    };
    if (match) {
      const last = match.moves.at(-1);
      const { marked } = this;
      const isWon = match.result !== null && match.position.castles === undefined;
      if (!this.stands) for (const cell of [last?.from, last?.to]) if (!marked.includes(cell ?? -1)) add(cell, 'last');
      for (const cell of marked) add(cell, isWon ? 'won' : 'marked', this.stands ? 'ring' : 'square');
      add(picked, 'picked');
      for (const cell of targets) add(cell, 'target', match.position.cells[cell] === EMPTY ? 'dot' : 'ring');
      if (!this.stands) add(cursor, 'cursor');
    }
    // Those in the rack are seen from both sides
    const spots = shown.flatMap((one) =>
      this.stands ? [-1, 1].map((side) => ({ ...one, side })) : [{ ...one, side: 1 }],
    );
    while (this.tints.length < spots.length) {
      const material = new THREE.MeshBasicMaterial({
        transparent: true,
        depthWrite: false,
        side: THREE.DoubleSide,
        forceSinglePass: true,
      });
      const mesh = new THREE.Mesh(this.shapes.square, material);
      this.tints.push(mesh);
      this.board.add(mesh);
    }
    for (const [i, mesh] of this.tints.entries()) {
      const spot = spots[i];
      mesh.visible = spot !== undefined;
      if (!spot) continue;
      const { color, opacity } = TINTS[spot.tint];
      mesh.geometry = this.shapes[spot.shape];
      mesh.material.color.set(color);
      mesh.material.opacity = opacity;
      mesh.position.copy(this.spotOf(spot.cell));
      // Each a hair above the one before
      if (this.stands) mesh.position.z = spot.side * (RACK.thick / 2 + 0.006 + i * 0.0002);
      else mesh.position.y += 0.0012 + i * 0.0003;
    }
    this.showGhost(cursor);
  }

  /** Where nothing is moved, but put there, that's what is seen under the cursor. */
  private showGhost(cursor: number | null) {
    this.ghost?.removeFromParent();
    this.ghost = null;
    const { match } = this;
    if (!match || cursor === null || !match.options.some(({ from, to }) => from === null && to === cursor)) return;
    this.ghost = this.maker.makeGhost(this.game, lettered('o', match.position.turn));
    this.ghost.position.copy(this.spotOf(cursor));
    this.board.add(this.ghost);
  }

  /** `isClose` is whether anyone could tell the pieces apart from there. */
  update(seconds: number, isClose: boolean) {
    this.changed += seconds;
    const part = THREE.MathUtils.clamp(this.changed / GROWS, 0, 1);
    // Out of the top of the table, a little too far, and back
    this.top.scale.setScalar(1 + (GROWN - 1) * (1 - part) ** 2 + Math.sin(part * Math.PI) * BULGE);
    // About the top of the table, not the ground
    this.top.position.y = TABLE.height * (1 - this.top.scale.y);
    this.board.visible = isClose;
    if (!isClose) return;
    this.time += seconds;
    const isOver = this.match !== null && this.match.result !== null;
    for (const piece of this.pieces) this.move(piece, seconds, isOver);
    for (const one of this.gone) {
      one.time += seconds;
      // Until whoever takes it is there
      const part = THREE.MathUtils.clamp((one.time - MOVES.seconds * 0.7) / GOES, 0, 1);
      one.mesh.scale.setScalar(Math.max(1e-3, 1 - part ** 2));
      if (part === 1) one.mesh.removeFromParent();
    }
    this.gone = this.gone.filter(({ mesh }) => mesh.parent !== null);
  }

  private move(piece: Piece, seconds: number, isOver: boolean) {
    const { mesh, from } = piece;
    const spot = this.spotOf(piece.cell);
    piece.time += seconds;
    if (from) {
      const part = Math.min(1, piece.time / MOVES.seconds);
      mesh.position.lerpVectors(from, spot, THREE.MathUtils.smootherstep(part, 0, 1));
      mesh.position.y += Math.sin(part * Math.PI) * MOVES.high;
      if (part < 1) return;
      piece.from = null;
      this.tell(spot, this.takes);
      this.takes = false;
    }
    if (piece.above > 0 || piece.speed !== 0) {
      piece.speed += FALLS.gravity * seconds;
      piece.above -= piece.speed * seconds;
      if (piece.above <= 0) {
        if (piece.speed > 0.4) this.tell(spot, false, piece.speed);
        piece.speed *= -FALLS.bounces;
        piece.above = 0;
        if (Math.abs(piece.speed) < 0.15) piece.speed = 0;
      }
    }
    mesh.position.copy(spot);
    mesh.position.y += piece.above;
    if (piece.cell === this.choice.picked) mesh.position.y += HELD;
    const which = this.marked.indexOf(piece.cell);
    if (which < 0 || piece.above > 0) return;
    if (this.stands) mesh.scale.setScalar(1);
    else if (isOver && this.match?.position.castles === undefined)
      mesh.position.y += Math.abs(Math.sin(this.time * HOPS.speed - which * HOPS.apart)) * HOPS.high;
  }

  private told = -Infinity;
  /** Not every one of those that are put there at once. */
  private tell(spot: THREE.Vector3, takes: boolean, speed = 1) {
    if (speed > 0 && this.time - this.told < 0.05) return;
    this.told = this.time;
    this.onPiece(this.board.localToWorld(spot.clone()), takes);
  }

  /** The cell someone points at, on the board or on a piece that stands there. */
  cellAt(ray: THREE.Raycaster): number | null {
    if (!this.match) return null;
    const { columns, rows } = this.match.rules;
    const size = CELLS[this.game];
    if (!this.stands) {
      const meshes = this.pieces.map(({ mesh }) => mesh);
      const [hit] = ray.intersectObjects(meshes, false);
      const piece = hit && this.pieces.find(({ mesh }) => mesh === hit.object);
      if (piece) return piece.cell;
    }
    this.normal.set(0, this.stands ? 0 : 1, this.stands ? 1 : 0).transformDirection(this.board.matrixWorld);
    this.plane.setFromNormalAndCoplanarPoint(this.normal, this.board.localToWorld(this.spotOf(0)));
    const at = ray.ray.intersectPlane(this.plane, new THREE.Vector3());
    if (!at) return null;
    this.board.worldToLocal(at);
    const column = Math.floor(at.x / size + columns / 2);
    if (column < 0 || column >= columns) return null;
    if (this.stands) {
      // Anywhere above or below it means that column
      return this.match.options.find(({ to }) => to % columns === column)?.to ?? null;
    }
    const row = Math.floor(rows / 2 - at.z / size);
    return row < 0 || row >= rows ? null : row * columns + column;
  }

  /** Where the camera is to see all of the board from a seat, in that part of the picture's height, and what it looks at. */
  viewFrom(seat: Seat, camera: THREE.PerspectiveCamera, free: number) {
    const { columns, rows } = RULES[this.game];
    const size = CELLS[this.game];
    const [wide, deep] = [columns * size, rows * size];
    const pitch = this.stands ? VIEW.rack : VIEW.flat;
    // How high the board is in the picture
    const high = deep * (this.stands ? Math.cos(pitch) : Math.sin(pitch));
    const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    const away = (Math.max(high / free, wide / camera.aspect) / 2 / half) * VIEW.around + (deep / 2) * Math.cos(pitch);
    const side = seat ? -1 : 1;
    const middle = this.stands ? TABLE.height + RACK.feet + deep / 2 : BOARD_TOP;
    const target = this.root.localToWorld(new THREE.Vector3(0, middle, 0));
    const position = this.root.localToWorld(
      new THREE.Vector3(0, middle + Math.sin(pitch) * away, side * Math.cos(pitch) * away),
    );
    return { position, target };
  }

  dispose() {
    for (const shape of Object.values(this.shapes)) shape.dispose();
    for (const { material } of this.tints) material.dispose();
  }
}
