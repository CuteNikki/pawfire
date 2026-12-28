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
/** It goes along with the tail by this much, and else with the cloth: so it's hardly left behind, nor lifted off on one side. */
const WITH_TAIL = 0.85;
const [TAIL_JOINT, TAIL_JOINTS] = [7, 4];
/** It's surely cut off where it would be this much further out than the cloth. */
const CUT_OFF = -0.3;
/** How large the squares are that triangles are sorted into, in metres. */
const SQUARE = 0.01;

/** How far back something is at a spot as seen from right behind it, or null if there's nothing. */
function backOf(position: ArrayLike<number>, index: ArrayLike<number>) {
  const squares = new Map<number, number[]>();
  const square = (x: number, y: number) => Math.floor(x / SQUARE) * 1000 + Math.floor(y / SQUARE);
  for (let i = 0; i < index.length; i += 3) {
    const [xs, ys, zs] = [0, 1, 2].map((k) => [0, 1, 2].map((n) => position[index[i + n]! * 3 + k]!)) as [number[], number[], number[]];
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
    let back: number | null = null;
    for (const i of squares.get(square(x, y)) ?? []) {
      const [a, b, c] = [0, 1, 2].map((n) => index[i + n]! * 3) as [number, number, number];
      const [ax, ay, bx, by, cx, cy] = [position[a]! - x, position[a + 1]! - y, position[b]! - x, position[b + 1]! - y, position[c]! - x, position[c + 1]! - y];
      const [u, v, w] = [bx * cy - cx * by, cx * ay - ax * cy, ax * by - bx * ay];
      if ((u < 0 || v < 0 || w < 0) && (u > 0 || v > 0 || w > 0)) continue;
      const sum = u + v + w;
      if (!sum) continue;
      const z = (position[a + 2]! * u + position[b + 2]! * v + position[c + 2]! * w) / sum;
      if (z < 0 && (back === null || z < back)) back = z;
    }
    return back;
  };
}

/** `body` is the fur with its tail, and `out` how far the cloth lets that out. Nothing comes back if there's no tail to be seen. */
export function tailRim(THREE: any, cloth: any, body: any, out: number) {
  const [position, joints, weights] = ['position', 'skinIndex', 'skinWeight'].map((name) => cloth.getAttribute(name));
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
  const isRoot = (i: number) => [0, 1, 2, 3].reduce((sum, k) => sum + (furJoints.getComponent(i, k) > TAIL_JOINT && furJoints.getComponent(i, k) < TAIL_JOINT + TAIL_JOINTS ? furWeights.getComponent(i, k) : 0), 0) < 0.5;
  const corners = Array.from(body.index.array as Uint32Array);
  const furBack = backOf(fur, corners.filter((_, i) => [0, 1, 2].every((k) => isRoot(corners[i - (i % 3) + k]!))));
  /** Below 0 where fur is further back than the cloth or cut off, null where there's no cloth. */
  const isOut = (spot: Flat) => {
    const z = back(spot);
    return z === null ? null : (furBack(spot) ?? -1) - z;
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
  const edge = Array.from({ length: AROUND }, (_, i): Flat | null => {
    const way = (i / AROUND) * Math.PI * 2;
    const at = (far: number): Flat => [Math.sin(way) * far, middle + Math.cos(way) * far];
    for (let far = STEP; far < FURTHEST; far += STEP) {
      const there = isOut(at(far));
      if (there === null) return null;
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
  });
  const spots: number[] = [];
  /** Its rows from the inside out, for each spot around: where they are, or none if there's no cloth. */
  const rows = edge.map((spot, i) => {
    if (!spot) return null;
    const [before, after] = [edge[(i + AROUND - 1) % AROUND] ?? spot, edge[(i + 1) % AROUND] ?? spot];
    const [x, y] = [before[1] - after[1], after[0] - before[0]];
    const long = Math.hypot(x, y) || 1;
    const across = [-INSIDE, 0, WIDTH].map((by): Flat => [spot[0] + (x / long) * by, spot[1] + (y / long) * by]);
    const backs = across.map(back);
    if (backs.some((z, k) => z === null || Math.abs(z - (backs[1] ?? 0)) > EDGE)) return null;
    const first = spots.length / 3;
    across.forEach((at, k) => spots.push(...at, backs[k]! + (k ? -ABOVE : BELOW)));
    return { first, back: backs[1]! };
  });
  const index: number[] = [];
  rows.forEach((row, i) => {
    const next = rows[(i + 1) % AROUND];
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
  shape.setAttribute('normal', new THREE.BufferAttribute(Float32Array.from({ length: count * 3 }, (_, i) => (i % 3 === 1 ? -1 : 0)), 3));
  // It bends like the cloth right there
  const [jointsOf, weightsOf] = [new Uint16Array(count * 4), new Float32Array(count * 4)];
  for (let i = 0; i < count; i++) {
    let [closest, least] = [0, Infinity];
    for (let k = 0; k < position.count; k++) {
      const far = (position.getX(k) - spots[i * 3]!) ** 2 + (position.getY(k) - spots[i * 3 + 1]!) ** 2 + (position.getZ(k) - spots[i * 3 + 2]!) ** 2;
      if (far < least) [closest, least] = [k, far];
    }
    const pulls = [0, 1, 2, 3].map((k) => [joints.getComponent(closest, k), weights.getComponent(closest, k)] as const).sort((a, b) => b[1] - a[1]).slice(0, 3);
    const total = pulls.reduce((sum, [, pull]) => sum + pull, 0);
    [[TAIL_JOINT, WITH_TAIL] as const, ...pulls.map(([joint, pull]) => [joint, (pull / total) * (1 - WITH_TAIL)] as const)].forEach(([joint, pull], k) => {
      jointsOf[i * 4 + k] = joint;
      weightsOf[i * 4 + k] = pull;
    });
    // The tail takes it out by that much again
    spots[i * 3 + 2]! += out * WITH_TAIL;
  }
  shape.setAttribute('position', new THREE.BufferAttribute(Float32Array.from(spots), 3));
  shape.setAttribute('skinIndex', new THREE.BufferAttribute(jointsOf, 4));
  shape.setAttribute('skinWeight', new THREE.BufferAttribute(weightsOf, 4));
  return shape;
}
