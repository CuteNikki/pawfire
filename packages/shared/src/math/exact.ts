/**
 * The same as in `Math`, to the last digit in every browser and on the server. Those of `Math` may differ a little
 * from one to the other, which is enough to grow another tree on an island. Everything here is made of nothing but
 * sums, products and square roots, which are the same everywhere.
 */

/** A quarter of a turn in two parts, for nothing to get lost when many of them are taken away. */
const QUARTER = [1.57079632673412561417, 6.07710050650619224932e-11] as const;

/** The sine of an angle of at most an eighth of a turn, and its cosine. */
function smallSin(x: number) {
  const z = x * x;
  const tail =
    8.33333333332248946124e-3 +
    z *
      (-1.98412698298579493134e-4 +
        z * (2.75573137070700676789e-6 + z * (-2.50507602534068634195e-8 + z * 1.58969099521155010221e-10)));
  return x + x * z * (-1.66666666666666324348e-1 + z * tail);
}
function smallCos(x: number) {
  const z = x * x;
  const tail =
    4.16666666666666019037e-2 +
    z *
      (-1.38888888888741095749e-3 +
        z *
          (2.48015872894767294178e-5 +
            z * (-2.75573143513906633035e-7 + z * (2.0875723212981748279e-9 - z * 1.13596475577881948265e-11))));
  return 1 - z / 2 + z * z * tail;
}

/** The sine of an angle that is `quarters` further. */
function turned(x: number, quarters: number) {
  const whole = Math.round(x / (Math.PI / 2));
  const rest = x - whole * QUARTER[0] - whole * QUARTER[1];
  switch ((((whole + quarters) % 4) + 4) % 4) {
    case 0:
      return smallSin(rest);
    case 1:
      return smallCos(rest);
    case 2:
      return -smallSin(rest);
    default:
      return -smallCos(rest);
  }
}
export const sin = (x: number) => turned(x, 0);
export const cos = (x: number) => turned(x, 1);

export const hypot = (x: number, y: number) => Math.sqrt(x * x + y * y);

function atan(x: number): number {
  if (x < 0) return -atan(-x);
  if (x > 1) return Math.PI / 2 - atan(1 / x);
  // Half of the angle, twice, which leaves little to add up
  let small = x / (1 + Math.sqrt(1 + x * x));
  small /= 1 + Math.sqrt(1 + small * small);
  const z = small * small;
  let sum = 0;
  for (let n = 23; n > 0; n -= 2) sum = 1 / n - z * sum;
  return 4 * small * sum;
}
export function atan2(y: number, x: number) {
  if (x > 0) return atan(y / x);
  if (x < 0) return atan(y / x) + (y < 0 ? -Math.PI : Math.PI);
  return y === 0 ? 0 : y > 0 ? Math.PI / 2 : -Math.PI / 2;
}

/** For numbers below 1, or not much above. */
export function exp(x: number) {
  if (x < -40) return 0;
  const doubled = Math.round(x / Math.LN2);
  const rest = x - doubled * Math.LN2;
  let sum = 1;
  for (let n = 14; n > 0; n--) sum = 1 + (rest / n) * sum;
  for (let i = doubled; i < 0; i++) sum /= 2;
  for (let i = doubled; i > 0; i--) sum *= 2;
  return sum;
}
