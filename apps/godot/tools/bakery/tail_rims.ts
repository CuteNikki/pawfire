// The line around where a tail comes out of clothes. That of the tail itself is a bigger shape of which only the far side is drawn,
// and for a short one that all lies in the cloth, which looks like a round hole in it then. So there's a strip of ink on the cloth
// around it, as along the edges of what's sewn on (`rim` in Pawfire's sewing.ts), for every animal in everything it wears.
type Flat = [x: number, y: number];
/** How many spots there are all around, and how they're found: in steps outwards, then halfway in between so many times. */
const AROUND = 32;
const STEP = 0.004;
const TRIES = 12;
/** Between which heights a tail is, and how far to the side it goes at most, in metres. */
const [LOWEST, HIGHEST] = [0.1, 0.42];
const FURTHEST = 0.2;
/** How wide it is around the tail, and how far it goes on below it, for when that moves. */
const [WIDTH, INSIDE] = [0.012, 0.016];
/** How far above the cloth it is, and how far below it where it goes on: it would come through the fur there. */
const [ABOVE, BELOW] = [0.004, 0.02];
/** Where the cloth ends or something else lies on it, it's this much further away all at once. */
const EDGE = 0.045;
const [TAIL_JOINT, TAIL_JOINTS] = [7, 4];
/** It's surely cut off where it would be this much further out than the cloth. */
const CUT_OFF = -0.3;
/** How far inside of its edge the fur is looked at for what moves it, in metres. */
const WITHIN = 0.002;
/** How large the squares are that triangles are sorted into, in metres. */
const SQUARE = 0.01;

/** Three corners of a triangle, and how much each of them has to say about a spot in it. */
type Within = readonly (readonly [corner: number, share: number])[];
const add = (to: Map<number, number>, joint: number, pull: number) => to.set(joint, (to.get(joint) ?? 0) + pull);
/** How far back something is at a spot as seen from right behind it, and in which triangle that is, or null if there's nothing. */
function backOf(position: ArrayLike<number>, index: ArrayLike<number>) {
  const squares = new Map<number, number[]>();
  const square = (x: number, y: number) => Math.floor(x / SQUARE) * 1000 + Math.floor(y / SQUARE);
  for (let i = 0; i < index.length; i += 3) {
    const [xs, ys, zs] = [0, 1, 2].map((k) => [0, 1, 2].map((n) => position[index[i + n]! * 3 + k]!)) as [
      number[],
      number[],
      number[],
    ];
    if (Math.min(...zs) > 0 || Math.max(...ys) < LOWEST || Math.min(...ys) > HIGHEST) continue;
    for (let x = Math.floor(Math.min(...xs) / SQUARE); x <= Math.floor(Math.max(...xs) / SQUARE); x++)
      for (let y = Math.floor(Math.min(...ys) / SQUARE); y <= Math.floor(Math.max(...ys) / SQUARE); y++) {
        const key = x * 1000 + y;
        const there = squares.get(key);
        if (there) there.push(i);
        else squares.set(key, [i]);
      }
  }
  return ([x, y]: Flat) => {
    let [back, within]: [number | null, Within] = [null, []];
    for (const i of squares.get(square(x, y)) ?? []) {
      const [a, b, c] = [0, 1, 2].map((n) => index[i + n]! * 3) as [number, number, number];
      const [ax, ay, bx, by, cx, cy] = [
        position[a]! - x,
        position[a + 1]! - y,
        position[b]! - x,
        position[b + 1]! - y,
        position[c]! - x,
        position[c + 1]! - y,
      ];
      const [u, v, w] = [bx * cy - cx * by, cx * ay - ax * cy, ax * by - bx * ay];
      if ((u < 0 || v < 0 || w < 0) && (u > 0 || v > 0 || w > 0)) continue;
      const sum = u + v + w;
      if (!sum) continue;
      const z = (position[a + 2]! * u + position[b + 2]! * v + position[c + 2]! * w) / sum;
      if (z < 0 && (back === null || z < back))
        [back, within] = [z, [u, v, w].map((share, n) => [index[i + n]!, share / sum] as const)];
    }
    return back === null ? null : { z: back, within };
  };
}

/** Where it ends it's this much of its width on what someone's legs move, or it would stick out there, and it gets there over so many metres. */
const THIN = 0.12;
const THINNER = 0.035;
/** Shorter ones than this aren't there, in metres. */
const SHORTEST = 0.05;
/** How often each spot goes by those next to it, for a pocket below it not to give it a corner. */
const EVENED = 3;

/**
 * `body` is the fur with its tail, `out` how far the cloth lets that out, and `down` how far down there's no hem yet. Nothing comes back
 * if there's no tail to be seen.
 */
export function tailRim(
  THREE: any,
  cloth: any,
  body: any,
  out: number,
  down: number,
  isThin: boolean,
  shortest = SHORTEST,
) {
  const position = cloth.getAttribute('position');
  const back = backOf(position.array, cloth.index.array);
  // Fur close to the body goes along with that instead, so the root of a tail is drawn out longer and thinner
  const fur = Float32Array.from(body.getAttribute('position').array as Float32Array);
  const [furJoints, furWeights] = [body.getAttribute('skinIndex'), body.getAttribute('skinWeight')];
  for (let i = 0; i < fur.length / 3; i++)
    for (let k = 0; k < 4; k++) {
      const joint = furJoints.getComponent(i, k) - TAIL_JOINT;
      if (joint >= 0 && joint < TAIL_JOINTS) fur[i * 3 + 2]! -= out * furWeights.getComponent(i, k);
    }
  // Not the rest of a long one, which goes up behind the cloth: it's cut off, and hollow there
  const isRoot = (i: number) =>
    [0, 1, 2, 3].reduce(
      (sum, k) =>
        sum +
        (furJoints.getComponent(i, k) > TAIL_JOINT && furJoints.getComponent(i, k) < TAIL_JOINT + TAIL_JOINTS
          ? furWeights.getComponent(i, k)
          : 0),
      0,
    ) < 0.5;
  const corners = Array.from(body.index.array as Uint32Array);
  const furBack = backOf(
    fur,
    corners.filter((_, i) => [0, 1, 2].every((k) => isRoot(corners[i - (i % 3) + k]!))),
  );
  /** Below 0 where fur is further back than the cloth or cut off, null where there's no cloth. */
  const isOut = (spot: Flat) => {
    const cloth = back(spot);
    return cloth === null ? null : (furBack(spot)?.z ?? -1) - cloth.z;
  };
  let [first, last, most] = [0, 0, Infinity];
  for (let y = LOWEST; y < HIGHEST; y += STEP / 2) {
    const there = Math.max(isOut([0, y]) ?? Infinity, CUT_OFF);
    if (there > most) continue;
    if (there < most) first = y;
    [last, most] = [y, there];
  }
  const middle = (first + last) / 2;
  if (most > 0) return null;
  /** Where fur goes into the cloth in a direction from the middle, or null if the cloth ends before that. */
  const edgeAt = (way: number): Flat | null => {
    const at = (far: number): Flat => [Math.sin(way) * far, middle + Math.cos(way) * far];
    for (let far = STEP; far < FURTHEST; far += STEP) {
      const there = isOut(at(far));
      if (there === null || at(far)[1] < down) return null;
      if (there < 0) continue;
      let [low, high] = [far - STEP, far];
      for (let n = 0; n < TRIES; n++) {
        const half = (low + high) / 2;
        if ((isOut(at(half)) ?? 1) < 0) low = half;
        else high = half;
      }
      return at(high);
    }
    return null;
  };
  // Where the cloth ends it goes on to right there, or there would be a gap between it and the line along the hem
  const ways = Array.from({ length: AROUND }, (_, i) => (i / AROUND) * Math.PI * 2);
  const edge = ways.flatMap((way, i) => {
    const [here, next] = [edgeAt(way), edgeAt(ways[(i + 1) % AROUND]!)];
    if (!here === !next) return [here];
    let [some, none] = here ? [0, 1] : [1, 0];
    for (let n = 0; n < TRIES; n++) {
      const half = (some + none) / 2;
      if (edgeAt(way + (half * Math.PI * 2) / AROUND)) some = half;
      else none = half;
    }
    return [here, edgeAt(way + (some * Math.PI * 2) / AROUND)];
  });
  // What moves the fur there, by how much for each joint: all of the line goes along with that, to lie against it however the tail moves
  let pulls = edge.map((spot) => {
    const sums = new Map<number, number>();
    if (!spot) return sums;
    const long = Math.hypot(spot[0], spot[1] - middle);
    const inside = [WITHIN, WITHIN * 2, 0].map((by): Flat => [
      spot[0] * (1 - by / long),
      spot[1] - ((spot[1] - middle) * by) / long,
    ]);
    const fur = inside.map(furBack).find((at) => at);
    if (!fur) throw new Error('There is no fur where the line around a tail should be');
    for (const [corner, share] of fur.within)
      for (let k = 0; k < 4; k++)
        add(sums, furJoints.getComponent(corner, k), share * furWeights.getComponent(corner, k));
    return sums;
  });
  for (let n = 0; n < EVENED; n++) {
    const [were, pulled] = [[...edge], pulls];
    pulls = pulled.map((own, i) => {
      const [before, after] = [i - 1, i + 1].map((k) => (k + were.length) % were.length) as [number, number];
      const [spot, last, next] = [were[i], were[before], were[after]];
      if (!spot || !last || !next) return own;
      edge[i] = [0, 1].map((k) => (last[k]! + spot[k]! * 2 + next[k]!) / 4) as unknown as Flat;
      const sums = new Map<number, number>();
      for (const [from, by] of [
        [pulled[before]!, 0.25],
        [own, 0.5],
        [pulled[after]!, 0.25],
      ] as const)
        for (const [joint, pull] of from) add(sums, joint, pull * by);
      return sums;
    });
  }
  // A bit of a line looks like dirt
  const begins = edge.findIndex((spot, i) => spot && !edge.at(i - 1));
  for (let i = 0, run: number[] = []; begins >= 0 && i <= edge.length; i++) {
    const at = (begins + i) % edge.length;
    if (edge[at] && i < edge.length) run.push(at);
    else {
      const long = run
        .slice(1)
        .reduce((sum, k, n) => sum + Math.hypot(edge[k]![0] - edge[run[n]!]![0], edge[k]![1] - edge[run[n]!]![1]), 0);
      if (long < shortest) for (const k of run) edge[k] = null;
      run = [];
    }
  }
  /** How far it is from there to where it ends, along it. */
  const left = edge.map((_, i) =>
    Math.min(
      ...[1, -1].map((way) => {
        let far = 0;
        for (let k = 0; k < edge.length; k++) {
          const [here, next] = [edge.at((i + way * k) % edge.length), edge.at((i + way * (k + 1)) % edge.length)];
          if (!here || !next) return far;
          far += Math.hypot(here[0] - next[0], here[1] - next[1]);
        }
        return Infinity;
      }),
    ),
  );
  const spots: number[] = [];
  const pulledBy: (readonly [joint: number, pull: number])[][] = [];
  /** Its rows from the inside out, for each spot around: where they are, or none if there's no cloth. */
  const rows = edge.map((spot, i) => {
    if (!spot) return null;
    const [before, after] = [edge.at(i - 1) ?? spot, edge[(i + 1) % edge.length] ?? spot];
    const [x, y] = [before[1] - after[1], after[0] - before[0]];
    const long = Math.hypot(x, y) || 1;
    const share = Math.min(1, left[i]! / THINNER);
    const across = [-INSIDE * (THIN + (1 - THIN) * share), 0, WIDTH * (isThin ? THIN + (1 - THIN) * share : 1)].map(
      (by): Flat => [spot[0] + (x / long) * by, spot[1] + (y / long) * by],
    );
    // Beside the hem there may be no more cloth: it's as far back there as where it still was
    const own = (back(spot) ?? back([spot[0], spot[1] + STEP]))!.z;
    const backs = across.map((at) => back(at)?.z ?? own).map((z) => (Math.abs(z - own) > EDGE ? own : z));
    const first = spots.length / 3;
    across.forEach((at, k) => spots.push(...at, backs[k]! + (k ? -ABOVE : BELOW)));
    const most = [...pulls[i]!].sort((a, b) => b[1] - a[1]).slice(0, 4);
    const total = most.reduce((sum, [, pull]) => sum + pull, 0);
    pulledBy.push(most.map(([joint, pull]) => [joint, pull / total] as const));
    return { first, back: own };
  });
  const index: number[] = [];
  rows.forEach((row, i) => {
    const next = rows[(i + 1) % edge.length];
    if (!row || !next || Math.abs(row.back - next.back) > EDGE) return;
    for (const k of [0, 1]) {
      const [a, b, c, d] = [row.first + k, row.first + k + 1, next.first + k + 1, next.first + k] as const;
      // Inside out, for only what draws lines to draw it
      index.push(a, c, b, a, d, c);
    }
  });
  if (!index.length) return null;
  const count = spots.length / 3;
  const shape = new THREE.BufferGeometry().setIndex(index);
  shape.setAttribute(
    'normal',
    new THREE.BufferAttribute(
      Float32Array.from({ length: count * 3 }, (_, i) => (i % 3 === 1 ? -1 : 0)),
      3,
    ),
  );
  const [jointsOf, weightsOf] = [new Uint16Array(count * 4), new Float32Array(count * 4)];
  for (let i = 0; i < count; i++) {
    pulledBy[Math.floor(i / 3)]!.forEach(([joint, pull], k) => {
      jointsOf[i * 4 + k] = joint;
      weightsOf[i * 4 + k] = pull;
      // The tail takes it out by that much again
      if (joint >= TAIL_JOINT && joint < TAIL_JOINT + TAIL_JOINTS) spots[i * 3 + 2]! += out * pull;
    });
  }
  shape.setAttribute('position', new THREE.BufferAttribute(Float32Array.from(spots), 3));
  shape.setAttribute('skinIndex', new THREE.BufferAttribute(jointsOf, 4));
  shape.setAttribute('skinWeight', new THREE.BufferAttribute(weightsOf, 4));
  return shape;
}
