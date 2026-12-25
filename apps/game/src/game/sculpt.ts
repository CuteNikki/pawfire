import * as THREE from 'three';

/**
 * Shapes described by how far any point is from their surface, below 0 inside. Unlike meshes they can melt
 * into each other, which is what makes a cat out of a handful of balls and cones look like one piece.
 */
export type Field = (x: number, y: number, z: number) => number;
export type Vector = readonly [x: number, y: number, z: number];

export function ball([cx, cy, cz]: Vector, [rx, ry, rz]: Vector): Field {
  return (x, y, z) => {
    const [px, py, pz] = [(x - cx) / rx, (y - cy) / ry, (z - cz) / rz];
    const outer = Math.hypot(px, py, pz);
    const inner = Math.hypot(px / rx, py / ry, pz / rz);
    return inner === 0 ? -Math.min(rx, ry, rz) : (outer * (outer - 1)) / inner;
  };
}

/** A stick with round ends, `from` and `to` thick. `flat` below 1 squeezes it from front to back. */
export function stick(a: Vector, b: Vector, from: number, to: number, flat = 1): Field {
  const [bx, by, bz] = [b[0] - a[0], b[1] - a[1], (b[2] - a[2]) / flat];
  // Never 0, for one that ends where it starts
  const length = bx * bx + by * by + bz * bz || 1;
  return (x, y, z) => {
    const [px, py, pz] = [x - a[0], y - a[1], (z - a[2]) / flat];
    const t = Math.min(1, Math.max(0, (px * bx + py * by + pz * bz) / length));
    return Math.hypot(px - bx * t, py - by * t, pz - bz * t) - (from + (to - from) * t);
  };
}

/** A ring lying flat. */
export function ring([cx, cy, cz]: Vector, [rx, rz]: readonly [number, number], thickness: number, height = 1): Field {
  return (x, y, z) => {
    const [px, py, pz] = [x - cx, (y - cy) / height, ((z - cz) * rx) / rz];
    return Math.hypot(Math.hypot(px, pz) - rx, py) - thickness;
  };
}

/**
 * A triangle with round edges: two corners of its base, then its tip. Front to back it's `base` thick at the
 * bottom and gets thinner all the way up to `tip`.
 */
export function wedge(corners: readonly [Vector, Vector, Vector], round: number, base: number, tip: number): Field {
  const [a, b, c] = corners;
  const foot = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2] as const;
  const [ux, uy] = [c[0] - foot[0], c[1] - foot[1]];
  return (x, y, z) => {
    let nearest = Infinity;
    let inside = true;
    corners.forEach(([ax, ay], i) => {
      const [bx, by] = corners[(i + 1) % 3] ?? [0, 0];
      const [ex, ey, px, py] = [bx - ax, by - ay, x - ax, y - ay];
      const t = Math.min(1, Math.max(0, (px * ex + py * ey) / (ex * ex + ey * ey)));
      nearest = Math.min(nearest, Math.hypot(px - ex * t, py - ey * t));
      if (ex * py - ey * px < 0) inside = false;
    });
    const up = Math.min(1, Math.max(0, ((x - foot[0]) * ux + (y - foot[1]) * uy) / (ux * ux + uy * uy)));
    const across = inside ? -nearest : nearest;
    const along = Math.abs(z - foot[2] - (c[2] - foot[2]) * up) - (base + (tip - base) * up) / 2;
    return Math.hypot(Math.max(across, 0), Math.max(along, 0)) + Math.min(0, Math.max(across, along)) - round;
  };
}

/** Joins shapes, melting them together where they are closer than `melt`. */
export function join(melt: number, ...fields: Field[]): Field {
  return (x, y, z) => {
    let result = Infinity;
    for (const field of fields) {
      const distance = field(x, y, z);
      const near = Math.max(0, melt - Math.abs(result - distance)) / melt;
      result = Math.min(result, distance) - (near === 0 ? 0 : (near * near * melt) / 4);
    }
    return result;
  };
}

/** Takes `away` out of a shape, with a soft edge. */
export function cut(melt: number, field: Field, away: Field): Field {
  const outside = join(melt, (x, y, z) => -field(x, y, z), away);
  return (x, y, z) => -outside(x, y, z);
}

/** Standing up and facing ahead: a flat piece with round edges, `from` and `to` wide around the ends of a line. */
export function flap(a: Vector, b: Vector, from: number, to: number, round: number): Field {
  const middle = stick([a[0], a[1], 0], [b[0], b[1], 0], from - round, to - round);
  return (x, y, z) => Math.hypot(Math.max(0, middle(x, y, 0)), z - a[2]) - round;
}

/** The same shape, turned around an upright line through `middle`, by so many radians from its front to its left. */
export function turned(field: Field, [cx, , cz]: Vector, angle: number): Field {
  const [cos, sin] = [Math.cos(angle), Math.sin(angle)];
  return (x, y, z) => field(cx + (x - cx) * cos - (z - cz) * sin, y, cz + (x - cx) * sin + (z - cz) * cos);
}

/** The same outline as a shape has from its side, but only half as thick as given, and thinner towards its edge. */
export function flat(field: Field, thick: number): Field {
  const edge = thick * 1.7;
  return (x, y, z) => {
    const [out, side] = [Math.max(0, field(0, y, z) + edge), x * (edge / thick)];
    const far = Math.hypot(out, side);
    // Divided by how fast that grows, which makes it a distance
    return far === 0 ? -thick : ((far - edge) * far) / Math.hypot(out, side * (edge / thick));
  };
}

/** The same shape on both sides. */
export const mirrored =
  (field: Field): Field =>
  (x, y, z) =>
    field(Math.abs(x), y, z);

/** How many spots wide the blocks are that are looked at as one. */
const BLOCK = 5;
/** Fields only roughly tell the distance, so a block has to be this many times further away than its size. */
const SURE = 2.6;

/** Turns a shape into a mesh, by finding its surface on a grid of `cell` metres (surface nets). */
export function sculpt(field: Field, min: Vector, max: Vector, cell: number) {
  const [nx, ny, nz] = [0, 1, 2].map((axis) => Math.ceil(((max[axis] ?? 0) - (min[axis] ?? 0)) / cell) + 1) as [
    number,
    number,
    number,
  ];
  const at = (i: number, j: number, k: number) => i + nx * (j + ny * k);
  const values = new Float32Array(nx * ny * nz);
  const measureAt = (i: number, j: number, k: number) => field(min[0] + i * cell, min[1] + j * cell, min[2] + k * cell);
  // Most of it is nowhere near the surface, so that's found out for a whole block at once
  const half = (BLOCK - 1) / 2;
  const clear = Math.sqrt(3) * half * cell * SURE;
  for (let k = 0; k < nz; k += BLOCK) {
    for (let j = 0; j < ny; j += BLOCK) {
      for (let i = 0; i < nx; i += BLOCK) {
        const distance = measureAt(i + half, j + half, k + half);
        const near = Math.abs(distance) < clear;
        for (let c = k; c < Math.min(k + BLOCK, nz); c++) {
          for (let b = j; b < Math.min(j + BLOCK, ny); b++) {
            for (let a = i; a < Math.min(i + BLOCK, nx); a++) {
              values[at(a, b, c)] = near ? measureAt(a, b, c) : distance;
            }
          }
        }
      }
    }
  }
  const value = (i: number, j: number, k: number) => values[at(i, j, k)] ?? 1;

  const slope = (x: number, y: number, z: number) => {
    const e = cell * 0.25;
    return new THREE.Vector3(
      field(x + e, y, z) - field(x - e, y, z),
      field(x, y + e, z) - field(x, y - e, z),
      field(x, y, z + e) - field(x, y, z - e),
    ).divideScalar(e * 2);
  };

  // One corner in every cell the surface passes through, in the middle of where it crosses the cell's edges
  const corners = new Int32Array(nx * ny * nz).fill(-1);
  const positions: number[] = [];
  const normals: number[] = [];
  for (let k = 0; k < nz - 1; k++) {
    for (let j = 0; j < ny - 1; j++) {
      for (let i = 0; i < nx - 1; i++) {
        const inside = value(i, j, k) < 0;
        if (CELL_CORNERS.every(([a, b, c]) => value(i + a, j + b, k + c) < 0 === inside)) continue;
        const middle = new THREE.Vector3();
        let crossings = 0;
        for (const [a, b] of CELL_EDGES) {
          const from = value(i + a[0], j + a[1], k + a[2]);
          const to = value(i + b[0], j + b[1], k + b[2]);
          if (from < 0 === to < 0) continue;
          const t = from / (from - to);
          middle.x += a[0] + (b[0] - a[0]) * t;
          middle.y += a[1] + (b[1] - a[1]) * t;
          middle.z += a[2] + (b[2] - a[2]) * t;
          crossings++;
        }
        middle
          .divideScalar(crossings)
          .add(new THREE.Vector3(i, j, k))
          .multiplyScalar(cell)
          .add(new THREE.Vector3(...min));
        // The grid only gets close to the surface, so move onto it
        for (let round = 0; round < 2; round++) {
          const direction = slope(middle.x, middle.y, middle.z);
          const steepness = Math.max(0.25, direction.lengthSq());
          middle.addScaledVector(direction, -field(middle.x, middle.y, middle.z) / steepness);
        }
        corners[at(i, j, k)] = positions.length / 3;
        positions.push(middle.x, middle.y, middle.z);
        const normal = slope(middle.x, middle.y, middle.z).normalize();
        normals.push(normal.x, normal.y, normal.z);
      }
    }
  }

  // Every edge of the grid that crosses the surface gets a square between the four cells around it
  const index: number[] = [];
  const square = (a: number, b: number, c: number, d: number, flip: boolean) => {
    const quad = [a, b, c, d].map((cellIndex) => corners[cellIndex] ?? -1) as [number, number, number, number];
    if (quad.includes(-1)) return;
    const [p, q, r, s] = quad;
    index.push(...(flip ? [p, r, q, p, s, r] : [p, q, r, p, r, s]));
  };
  for (let k = 1; k < nz - 1; k++) {
    for (let j = 1; j < ny - 1; j++) {
      for (let i = 1; i < nx - 1; i++) {
        const inside = value(i, j, k) < 0;
        if (inside !== value(i + 1, j, k) < 0) {
          square(at(i, j - 1, k - 1), at(i, j, k - 1), at(i, j, k), at(i, j - 1, k), !inside);
        }
        if (inside !== value(i, j + 1, k) < 0) {
          square(at(i - 1, j, k - 1), at(i - 1, j, k), at(i, j, k), at(i, j, k - 1), !inside);
        }
        if (inside !== value(i, j, k + 1) < 0) {
          square(at(i - 1, j - 1, k), at(i, j - 1, k), at(i, j, k), at(i - 1, j, k), !inside);
        }
      }
    }
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('normal', new THREE.Float32BufferAttribute(normals, 3));
  geometry.setIndex(index);
  return geometry;
}

const CELL_CORNERS: Vector[] = [
  [0, 0, 0],
  [1, 0, 0],
  [0, 1, 0],
  [1, 1, 0],
  [0, 0, 1],
  [1, 0, 1],
  [0, 1, 1],
  [1, 1, 1],
];
const CELL_EDGES = CELL_CORNERS.flatMap((corner) =>
  [0, 1, 2]
    .filter((axis) => corner[axis] === 0)
    .map((axis) => [corner, corner.map((value, i) => (i === axis ? 1 : value))] as unknown as [Vector, Vector]),
);

/**
 * Marks where a shape folds in on itself, or lies against `around`, for the drawn line to thin out there as
 * a pen stroke would.
 */
export function markFolds(geometry: THREE.BufferGeometry, around: Field) {
  const reach = 0.045;
  const position = geometry.getAttribute('position');
  const normal = geometry.getAttribute('normal');
  const folds = new Float32Array(position.count);
  for (let i = 0; i < position.count; i++) {
    // Straight out from an open surface, the surface is as far away as we went
    const room = around(
      position.getX(i) + normal.getX(i) * reach,
      position.getY(i) + normal.getY(i) * reach,
      position.getZ(i) + normal.getZ(i) * reach,
    );
    folds[i] = 1 - THREE.MathUtils.smoothstep(room / reach, 0.55, 0.93);
  }
  return geometry.setAttribute('fold', new THREE.BufferAttribute(folds, 1));
}

/** Works out a number for every corner of a mesh, such as how far it is from a patch of another color. */
export function measure(geometry: THREE.BufferGeometry, name: string, ...fields: Field[]) {
  const position = geometry.getAttribute('position');
  const values = new Float32Array(position.count * fields.length);
  for (let i = 0; i < position.count; i++) {
    fields.forEach((field, f) => {
      values[i * fields.length + f] = field(position.getX(i), position.getY(i), position.getZ(i));
    });
  }
  return geometry.setAttribute(name, new THREE.BufferAttribute(values, fields.length));
}
