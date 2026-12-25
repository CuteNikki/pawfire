import * as THREE from 'three';

import {
  beside,
  otherSeat,
  seatAt,
  SEATS,
  TABLE,
  type Body,
  type ClientEvent,
  type GameName,
  type Point,
  type Promotion,
  type Prop,
  type Seat,
} from '@campfire/shared';
import { mouse } from '@/mouse';

import type { Boards, Play } from './boards';
import type { Controls } from './controls';
import { land } from './here';
import { turn } from './remote-motion';

/** From how far away someone can go to a table, from its middle, and how far above or below it, in metres. */
const NEAR = { away: 2.1, high: 0.6 };
/** Where someone stands before they sit down, and where they go around the table, from its middle, in metres. */
const BEHIND = 1.24;
const CORNER = 0.95;
/** The hop onto the bench: how long it takes, more for every metre, in seconds, and how high it goes, in metres. */
const HOP = { seconds: 0.36, further: 0.12, high: 0.26 };
/** How long the camera takes to lean over the board, in seconds, and from where on the player's own cat is in its way. */
const LEAN = { seconds: 0.9, inside: 0.55 };
/** The room at the bottom of the screen for what's going on, in pixels. */
export const PANEL = 100;
/** How far a direction has to be held for the next cell, and how long until the one after that, in seconds. */
const STEER = { pushed: 0.5, first: 0.32, next: 0.13 };

/** What the player sees at their table, and whether they look at the board or around. */
export interface AtBoard extends Play {
  looks: 'board' | 'around';
}

/** A free seat close by. */
export interface FreeSeat {
  at: number;
  seat: Seat;
  table: Prop;
  /** The one that's on it, which is what whoever sits there wants to play. */
  game: GameName;
  /** The id of who sits there already. */
  other: string | null;
}

interface Hop {
  from: THREE.Vector3;
  to: THREE.Vector3;
  yaw: number;
  time: number;
  lasts: number;
  sits: boolean;
}

/** The player at a table: how they sit down and get up, what they point at, and the camera that looks at the board. */
export class AtTable {
  /** On the way onto the bench, or off it. */
  private hop: Hop | null = null;
  private seated: { at: number; seat: Seat; table: Prop } | null = null;
  private looksAround = false;
  /** How much the camera leans over the board, from 0 to 1, and from where. */
  private leaning = 0;
  private view: { position: THREE.Vector3; target: THREE.Vector3 } | null = null;
  private lent: (() => void) | null = null;
  /** Whether all keys were let go of since the game ended, as those who still press them don't mean to get up. */
  private rested = false;
  private wait = 0;
  private told = '';
  /** Where a finger or a button of the mouse went down. */
  private pressed: number | null = null;
  /** Hears about it when something is different. */
  onChange: (now: AtBoard | null) => void = () => {};

  constructor(
    private canvas: HTMLCanvasElement,
    private camera: THREE.PerspectiveCamera,
    private send: (event: ClientEvent) => void,
    private boards: () => Boards,
    private id: () => string,
    signal: AbortSignal,
  ) {
    const point = ({ clientX, clientY }: PointerEvent) => {
      const { left, top, width, height } = canvas.getBoundingClientRect();
      const spot = new THREE.Vector2(((clientX - left) / width) * 2 - 1, 1 - ((clientY - top) / height) * 2);
      this.boards().point(this.id(), spot, this.camera);
    };
    canvas.addEventListener('pointermove', (event) => this.leans && point(event), { signal });
    canvas.addEventListener(
      'pointerdown',
      (event) => {
        if (!this.leans || event.button !== 0) return;
        point(event);
        const { cursor, moves } = this.boards();
        this.pressed = cursor;
        // Pieces are picked up right away, and new ones put down once it's clear where
        if (moves(this.id())) this.pick(false);
      },
      { signal },
    );
    canvas.addEventListener(
      'pointerup',
      (event) => {
        if (!this.leans || event.button !== 0) return;
        point(event);
        const boards = this.boards();
        // Either dragged there, or clicked one after the other
        if (!boards.moves(this.id())) this.pick(false);
        else if (boards.holds && boards.cursor !== this.pressed) this.pick(false);
        if (event.pointerType === 'touch') boards.point(this.id(), null, this.camera);
      },
      { signal },
    );
    canvas.addEventListener('pointerleave', () => this.leans && this.boards().point(this.id(), null, this.camera), {
      signal,
    });
  }

  /** Whether they sit at one, or are about to. */
  get sits() {
    return this.seated !== null || this.hop !== null;
  }

  /** Whether they are on the bench. */
  get isSettled() {
    return this.seated !== null && this.hop === null;
  }

  /** Whether the camera looks at the board, which has the mouse and the fingers for itself then. */
  get leans() {
    return this.wants && this.leaning > 0.5;
  }

  /** Whether the player's own cat would be in the picture. */
  get isInside() {
    return this.leaning > LEAN.inside;
  }

  /** Whether it's on its way there, or is there already. */
  get wants() {
    if (this.hop || !this.seated || this.looksAround) return false;
    return this.boards().views[this.seated.at]?.match !== null;
  }

  /** The closest seat someone could take. */
  findSeat({ x, y, z }: Body): FreeSeat | null {
    const near = this.boards()
      .views.map((view, at) => ({ view, at, away: Math.hypot(view.table.x - x, view.table.z - z) }))
      .filter(({ view, away }) => away < NEAR.away && Math.abs(view.table.y - y) < NEAR.high)
      .sort((a, b) => a.away - b.away);
    for (const { view, at } of near) {
      const { table, game, state } = view;
      const free = SEATS.filter((seat) => !state?.seats[seat]);
      const far = (seat: Seat) => {
        const spot = seatAt(table, seat);
        return Math.hypot(spot.x - x, spot.z - z);
      };
      const seat = free.sort((a, b) => far(a) - far(b))[0];
      if (state && seat !== undefined) return { at, seat, table, game, other: state.seats[otherSeat(seat)] };
    }
    return null;
  }

  /** The spots to walk to, one after the other, to sit down there: straight behind the bench, or around the table. */
  wayTo({ table, seat }: FreeSeat, { x, z }: Point) {
    const { rotation } = table;
    const side = seat ? -1 : 1;
    const behind = beside(table, rotation, side * BEHIND);
    const [sin, cos] = [Math.sin(rotation), Math.cos(rotation)];
    const [dx, dz] = [x - table.x, z - table.z];
    const along = (dx * sin + dz * cos) * side;
    if (along > TABLE.bench.to) return [behind];
    const across = dx * cos - dz * sin < 0 ? -CORNER : CORNER;
    return [beside(table, rotation, side * TABLE.bench.to, across), behind];
  }

  /** After something has changed at a table: sits down or gets up, whatever the server says. */
  check(at: number, body: Body) {
    const found = this.boards().seatOf(this.id());
    if (found && !this.seated) {
      const { seat, table } = found;
      this.seated = { at: found.at, seat, table };
      this.looksAround = false;
      const { x, y, z, yaw } = seatAt(table, seat);
      this.start(body, new THREE.Vector3(x, y, z), yaw, true);
      this.boards().refresh(this.id());
    } else if (!found && this.seated?.at === at) {
      const { table, seat } = this.seated;
      this.seated = null;
      const { x, z } = beside(table, table.rotation, (seat ? -1 : 1) * BEHIND);
      this.start(body, new THREE.Vector3(x, land.floorHeight(x, z), z), seatAt(table, seat).yaw, false);
      this.boards().refresh(this.id());
    } else this.changed(at);
  }

  /** Something else is on the board now, which only matters if it's the player's. */
  changed(at: number) {
    if (this.seated?.at === at) this.boards().refresh(this.id());
  }

  private start({ x, y, z }: Body, to: THREE.Vector3, yaw: number, sits: boolean) {
    const from = new THREE.Vector3(x, y, z);
    this.hop = { from, to, yaw, sits, time: 0, lasts: HOP.seconds + from.distanceTo(to) * HOP.further };
  }

  /** They are somewhere else all of a sudden. */
  forget() {
    this.seated = this.hop = null;
    this.boards().refresh(this.id());
  }

  /** Keeps the player on the bench, or on their way there. Returns which way they look, and whether they just sat down. */
  keep(body: Body, yaw: number, seconds: number, controls: Controls): { yaw: number; arrived: boolean } {
    const { hop } = this;
    if (hop) {
      controls.takeJump();
      hop.time += seconds;
      const part = Math.min(1, hop.time / hop.lasts);
      const { x, y, z } = new THREE.Vector3().lerpVectors(hop.from, hop.to, part);
      Object.assign(body, { x, z, y: y + Math.sin(part * Math.PI) * HOP.high, vx: 0, vz: 0, rise: 0 });
      body.grounded = part === 1;
      if (part === 1) this.hop = null;
      return { yaw: yaw + turn(yaw, hop.yaw) * (1 - Math.exp(-14 * seconds)), arrived: part === 1 && hop.sits };
    }
    this.steer(controls, seconds);
    return { yaw, arrived: false };
  }

  /** Goes over the board with keys or a stick, or gets up where there's no game to lose. */
  private steer(controls: Controls, seconds: number) {
    const boards = this.boards();
    const play = boards.playOf(this.id());
    const jump = controls.takeJump();
    const { x, y } = controls.direction();
    const steers = Math.max(Math.abs(x), Math.abs(y)) > STEER.pushed;
    // The server doesn't know yet that they are back
    if (!play) return;
    if (!play.turn) {
      if (!steers) this.rested = true;
      if (jump || (steers && this.rested)) this.getUp();
      return;
    }
    this.rested = false;
    if (this.looksAround) return;
    if (jump) this.pick(true);
    if (!steers) {
      this.wait = 0;
      return;
    }
    const isFirst = this.wait === 0;
    this.wait -= seconds;
    if (!isFirst && this.wait > 0) return;
    this.wait = isFirst ? STEER.first : STEER.next;
    // One way at a time, except for those who mean both
    const step = (value: number, other: number) => (Math.abs(value) * 2 > Math.abs(other) ? Math.sign(value) : 0);
    boards.steer(this.id(), step(x, y), -step(y, x));
  }

  private pick(withKeys: boolean) {
    const played = this.boards().pick(this.id(), withKeys);
    if (played) this.send({ type: 'play', ...played });
  }

  /** What a pawn becomes, or null to leave it where it was. */
  promote(into: Promotion | null) {
    const played = this.boards().promote(this.id(), into);
    if (played) this.send({ type: 'play', ...played });
  }

  getUp() {
    this.send({ type: 'get-up' });
  }

  /** Asks for that game, while there's nobody to play with, or for after this one. */
  want(game: GameName) {
    this.send({ type: 'next-game', game });
  }

  /** Looks at the board or around, or plays what the other one wants when it's over, or else the same again. */
  next() {
    const play = this.boards().playOf(this.id());
    if (play?.outcome) {
      const game = play.wants.theirs ?? play.game;
      if (play.other && play.wants.mine !== game) this.want(game);
    } else if (play?.turn) this.looksAround = !this.looksAround;
  }

  /** Leans over the board, or back to where the camera is otherwise. */
  look(seconds: number, isPosing: boolean) {
    const isOn = this.wants && !isPosing;
    if (isOn && !this.lent) this.lent = mouse.lend();
    if (!isOn && this.lent) {
      this.lent();
      this.lent = null;
    }
    this.leaning = THREE.MathUtils.clamp(this.leaning + ((isOn ? 1 : -1) * seconds) / LEAN.seconds, 0, 1);
    const view = this.seated && this.boards().views[this.seated.at];
    if (view?.match && this.seated)
      this.view = view.viewFrom(this.seated.seat, this.camera, 1 - PANEL / this.canvas.clientHeight);
    if (!this.view || this.leaning === 0) return;
    const { camera } = this;
    const { position, target } = this.view;
    const part = THREE.MathUtils.smootherstep(this.leaning, 0, 1);
    const [from, turned] = [camera.position.clone(), camera.quaternion.clone()];
    camera.position.copy(position);
    camera.lookAt(target);
    camera.position.lerpVectors(from, position, part);
    camera.quaternion.slerpQuaternions(turned, camera.quaternion.clone(), part);
    camera.updateMatrixWorld();
  }

  /** Tells what there is to show, whenever that changes. */
  tell() {
    const play = this.sits ? this.boards().playOf(this.id()) : null;
    const now = play && { ...play, looks: this.looksAround ? ('around' as const) : ('board' as const) };
    const text = JSON.stringify(now);
    if (text === this.told) return;
    this.told = text;
    this.onChange(now);
  }

  /** Back to the menu. */
  stop() {
    this.seated = this.hop = null;
    this.leaning = 0;
    this.lent?.();
    this.lent = null;
    this.tell();
  }
}
