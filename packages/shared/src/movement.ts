import { SHALLOWS, WADE_DEPTH, type Land } from './land';
import type { Prop } from './props';
import { ceilingAt, hasRoom, HIGHEST_TOP, pushOut, STEP_HEIGHT, surfaceAt } from './surfaces';

export const WALK_SPEED = 3.6;
export const RUN_SPEED = 6.4;
export const JUMP_SPEED = 6.8;
export const GRAVITY = 17;
/** How fast players speed up, slow down once they let go, and do either in the air, in m/s per second. */
const PUSH = { start: 42, stop: 34, air: 20 };
/** The highest step up onto logs, rocks and tents, which are there to jump on. */
const PROP_STEP = 0.2;
/** How fast whoever slips off an edge is moved away from it. */
const SLIP_SPEED = 2.5;
/** How fast the campfire sends up whoever lands in it. */
const HOT_SPEED = 4.5;
/** The steepest ground players can walk up, as height gained per metre. */
const MAX_SLOPE = 1.3;
const PLAYER_RADIUS = 0.35;
/** How far into something still counts as beside it, in metres. */
const TOUCHING = 0.15;

export interface Body {
  x: number;
  y: number;
  z: number;
  /** Upward speed, while in the air. */
  rise: number;
  grounded: boolean;
  /** Speed over the ground, in m/s. */
  vx: number;
  vz: number;
  /** The most it can move at in the air, which is how fast it left the ground. */
  pace: number;
}

/** What a player who just stands there has in common with every other one. */
export const STANDING = { rise: 0, grounded: true, vx: 0, vz: 0, pace: WALK_SPEED } as const;

export interface MoveInput {
  /** Direction on the ground, at most 1 long. */
  x: number;
  z: number;
  run: boolean;
  jump: boolean;
  /** Whether they wear a floatie, which carries them where it's deep. */
  floats?: boolean;
  /** Whether the campfire they're at doesn't burn, and is nothing but wood. */
  isCold?: boolean;
}

/** How far a floatie lets someone sink in, in metres. */
export const FLOAT_DEPTH = 0.28;

/** How much slower players get in water up to their chin, as a part of their speed. */
const WADING = 0.45;
/** The furthest down anyone sinks. */
export const SINK_DEPTH = 1.9;

/** How much deeper someone with a floatie goes to get under planks, in metres. */
export const DUCK_DEPTH = 0.26;

/** Whether a player at `y` can be at a spot: not too far out, and not inside any planks. */
const canStand = (land: Land, x: number, z: number, y: number, step: number, ducking: number) =>
  !land.isTooFar(x, z) && hasRoom(land, x, z, y, step, ducking);

/** Brings a player closer to the speed they want. */
function speedUp(body: Body, { x, z, run }: MoveInput, seconds: number) {
  // There's nothing to push off from in the air, so running has to start before the jump
  const wading = 1 - WADING * Math.min(1, Math.max(0, -body.y / WADE_DEPTH));
  const speed = body.grounded ? (run ? RUN_SPEED : WALK_SPEED) * wading : body.pace;
  const push = body.grounded ? (x || z ? PUSH.start : PUSH.stop) : PUSH.air;
  const [dx, dz] = [x * speed - body.vx, z * speed - body.vz];
  const part = Math.min(1, (push * seconds) / (Math.hypot(dx, dz) || 1));
  body.vx += dx * part;
  body.vz += dz * part;
}

/** Moves a player by one frame, changing `body`. `extras` is what stands there besides the usual. */
export function step(land: Land, body: Body, input: MoveInput, seconds: number, extras: readonly Prop[] = []) {
  const wasGrounded = body.grounded;
  speedUp(body, input, seconds);
  const before = surfaceAt(land, body.x, body.z, body.y, PROP_STEP);
  let x = body.x + body.vx * seconds;
  let z = body.z + body.vz * seconds;

  // Walking into something stops there and then. Whoever slips off its edge gets out of it bit by bit.
  const most = Math.hypot(body.vx, body.vz) * seconds + SLIP_SPEED * seconds;
  let pushed = false;
  for (const prop of [...land.near(x, z), ...extras]) {
    const push = pushOut(prop, x, z, body.y, PLAYER_RADIUS, PROP_STEP);
    if (!push) continue;
    const part = Math.min(1, most / Math.hypot(push.x, push.z));
    x += push.x * part;
    z += push.z * part;
    pushed = true;
  }
  // Nobody bounces back from a corner they keep walking into
  const isBack = (x - body.x) * body.vx + (z - body.z) * body.vz <= 0;
  if (pushed && isBack && body.grounded && (input.x || input.z) && isFree(land, body, extras))
    [x, z] = [body.x, body.z];

  // At the end of the sea they go along its edge, evenly
  if (land.isTooFar(x, z) && !land.isTooFar(body.x, body.z)) ({ x, z } = land.withinReach(x, z));

  // Blocked ahead, a player slides along whichever axis is still free
  const floats = input.floats ?? false;
  if (canEnter(land, body, x, z, floats)) {
    body.x = x;
    body.z = z;
  } else if (canEnter(land, body, x, body.z, floats)) {
    body.x = x;
  } else if (canEnter(land, body, body.x, z, floats)) {
    body.z = z;
  }

  const floor = surfaceAt(land, body.x, body.z, body.y, PROP_STEP);
  const floating = floats && floor.height < -FLOAT_DEPTH;
  if (floating) floor.height = -FLOAT_DEPTH;
  // There's nothing to push off from
  if (body.grounded && input.jump && !floating) {
    body.rise = JUMP_SPEED;
    body.grounded = false;
  }
  // Walking down a slope or a small step keeps the feet on the ground
  if (body.grounded && body.y - floor.height <= (floor.prop === before.prop ? STEP_HEIGHT : PROP_STEP)) {
    body.y = floor.height;
    return;
  }
  if (wasGrounded) body.pace = Math.max(WALK_SPEED, Math.hypot(body.vx, body.vz));
  body.grounded = false;
  body.rise -= GRAVITY * seconds;
  body.y += body.rise * seconds;
  // Heads stay below the roof
  const ceiling = Math.max(floor.height, ceilingAt(land, body.x, body.z, body.y));
  if (body.y > ceiling) {
    body.y = ceiling;
    body.rise = Math.min(0, body.rise);
  }
  if (body.y > floor.height) return;
  body.y = floor.height;
  // Nobody stays in a fire for long
  const hot = floor.prop?.kind === 'campfire' && !input.isCold;
  body.rise = hot ? HOT_SPEED : 0;
  body.grounded = !hot;
}

/** Whether nothing is in the way right where a player is, or hardly anything. */
const isFree = (land: Land, { x, y, z }: Body, extras: readonly Prop[]) =>
  [...land.near(x, z), ...extras].every((prop) => {
    const push = pushOut(prop, x, z, y, PLAYER_RADIUS, PROP_STEP);
    return !push || Math.hypot(push.x, push.z) < TOUCHING;
  });

function canEnter(land: Land, body: Body, x: number, z: number, floats: boolean) {
  // In the air nobody gets up a step, only over it
  const step = body.grounded ? STEP_HEIGHT : PROP_STEP;
  const floor = land.floorHeight(x, z, body.y + step);
  if (!canStand(land, x, z, Math.max(body.y, floor), step, floats ? DUCK_DEPTH : 0)) return false;
  // Water carries whoever is in it up the steep edge down there, however short a frame is
  const climb = floor - Math.max(body.y, -SHALLOWS.floor);
  if (climb <= 0) return true;
  // The edge of planks is a step, anything else a slope
  if (climb <= step && land.deckAt(x, z)) return true;
  return climb <= Math.max(0.02, Math.hypot(x - body.x, z - body.z) * MAX_SLOPE);
}

/** The highest a jump gets a player above where they jumped from. */
export const JUMP_HEIGHT = JUMP_SPEED ** 2 / (2 * GRAVITY);

/** Whether a position a client sent is one a player can be at. */
export function isReachable(land: Land, x: number, y: number, z: number) {
  const margin = 0.3;
  const floor = land.floorHeight(x, z, y + STEP_HEIGHT);
  if (!canStand(land, x, z, Math.max(y, floor), STEP_HEIGHT, DUCK_DEPTH)) return false;
  return (
    y >= Math.max(floor, -SINK_DEPTH) - margin && y <= Math.max(floor, -WADE_DEPTH) + JUMP_HEIGHT + HIGHEST_TOP + margin
  );
}

/**
 * How high and how far out someone who looks after the game can fly, in metres, for the whole island to be in sight.
 * And how fast: as usual, or in a hurry.
 */
export const FLIGHT = { top: 220, out: 100, speed: 9, fast: 40 };

export const canFlyTo = (land: Land, x: number, z: number) => land.outAtSea(x, z) <= FLIGHT.out;

/** The same for someone who flies, whom nothing is in the way of. */
export const isInFlight = (land: Land, x: number, y: number, z: number) =>
  canFlyTo(land, x, z) && y >= -SINK_DEPTH && y <= FLIGHT.top;

/**
 * Keeps a player's speed honest: distance is earned with time and spent by moving. A slow connection
 * can deliver a few moves at once, so a little is saved up.
 */
export class DistanceBudget {
  private static readonly most = RUN_SPEED * 1.5;
  private left = DistanceBudget.most;
  private last: number;

  constructor(now: number) {
    this.last = now;
  }

  /** Takes `distance` metres from the budget at `now` (in ms), or returns false if that's too far too soon. */
  spend(distance: number, now: number) {
    const earned = (Math.max(0, now - this.last) / 1000) * RUN_SPEED * 1.15;
    this.left = Math.min(DistanceBudget.most, this.left + earned);
    this.last = now;
    if (distance > this.left) return false;
    this.left -= distance;
    return true;
  }
}
