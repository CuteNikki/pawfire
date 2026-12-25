import { surfaceAt } from '@campfire/shared';

import { land } from './here';

interface Spot {
  x: number;
  y: number;
  z: number;
}

/** How far down it has to go for legs to dangle, in metres, and how far behind the edge that counts. */
const DROP = { height: 0.2, within: 0.3 };
/** Round and uneven tops start to fall away here. */
const ROUNDED = 0.06;
/** What it takes to step onto something, which isn't an edge. */
const STEP = 0.2;
const PRECISION = 0.02;
/** How far behind the edge a cat sits, for its legs to have room. */
const SEAT = 0.05;
/** How far away an edge can be to sit down on, in metres, and how far around to look for one, in radians. */
const NEARBY = { reach: 0.8, turn: Math.PI / 2, steps: 8 };

/** How far away the edge of what someone stands on is in a direction, or null without one in `reach`. */
export function edgeAhead({ x, y, z }: Spot, yaw: number, reach: number) {
  const heightAt = (distance: number) =>
    surfaceAt(land, x + Math.sin(yaw) * distance, z + Math.cos(yaw) * distance, y, STEP).height;
  let highest = y;
  for (let distance = 0; distance <= reach; distance += PRECISION) {
    const height = heightAt(distance);
    highest = Math.max(highest, height);
    if (height > highest - ROUNDED) continue;
    if (heightAt(distance + DROP.within) < highest - DROP.height) return distance;
  }
  return null;
}

/** Whether the legs of someone who sits there hang over an edge. */
export const dangles = (spot: Spot, yaw: number) => edgeAhead(spot, yaw, SEAT * 2 + PRECISION) !== null;

/** Where to sit down on the closest edge, out of those someone faces, or null if there is none. */
export function seatNearby(spot: Spot, yaw: number) {
  let best: { distance: number; yaw: number } | null = null;
  for (let i = -NEARBY.steps; i <= NEARBY.steps; i++) {
    const way = yaw + (i / NEARBY.steps) * NEARBY.turn;
    const distance = edgeAhead(spot, way, best?.distance ?? NEARBY.reach);
    if (distance !== null && distance < (best?.distance ?? Infinity)) best = { distance, yaw: way };
  }
  if (!best) return null;
  const ahead = best.distance - SEAT;
  return { x: spot.x + Math.sin(best.yaw) * ahead, z: spot.z + Math.cos(best.yaw) * ahead, yaw: best.yaw };
}
