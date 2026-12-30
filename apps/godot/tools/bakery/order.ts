// What makes converted shapes small to load: triangles next to each other come one after the other, and so do their corners. Numbers
// that repeat themselves take less room.

/** The same triangles, each turned and placed so that it goes on from the one before it wherever it can. */
export function inStrips(index: Uint32Array) {
  const count = index.length / 3;
  const edgeOf = (a: number, b: number) => (a < b ? a * 0x4000000 + b : b * 0x4000000 + a);
  /** The triangles at each edge. */
  const at = new Map<number, number[]>();
  for (let i = 0; i < count; i++) {
    for (let k = 0; k < 3; k++) {
      const edge = edgeOf(index[i * 3 + k]!, index[i * 3 + ((k + 1) % 3)]!);
      const there = at.get(edge);
      if (there) there.push(i);
      else at.set(edge, [i]);
    }
  }
  const isDone = new Uint8Array(count);
  const nextTo = (i: number) =>
    [0, 1, 2].flatMap((k) => {
      const [a, b] = [index[i * 3 + k]!, index[i * 3 + ((k + 1) % 3)]!];
      return at
        .get(edgeOf(a, b))!
        .filter((other) => !isDone[other])
        .map((other) => ({ other, a, b }));
    });
  const made: number[] = [];
  /** Those that still have something next to them. */
  const open: number[] = [];
  for (let from = 0; from < count; from++) {
    if (isDone[from]) continue;
    let now: { other: number; a: number; b: number } | undefined = {
      other: from,
      a: index[from * 3]!,
      b: index[from * 3 + 1]!,
    };
    while (now) {
      const { other, a, b } = now;
      isDone[other] = 1;
      open.push(other);
      // The new corner comes last
      const three = [0, 1, 2].map((k) => index[other * 3 + k]!);
      const last = three.findIndex((corner) => corner !== a && corner !== b);
      for (const k of [1, 2, 3]) made.push(three[(Math.max(0, last) + k) % 3]!);
      now = undefined;
      while (!now && open.length) {
        const next = nextTo(open.at(-1)!);
        if (!next.length) open.pop();
        // The one with the least left around it, or it stays behind alone
        else
          now = next
            .map((one) => ({ one, left: nextTo(one.other).length }))
            .reduce((best, one) => (one.left < best.left ? one : best)).one;
      }
    }
  }
  return Uint32Array.from(made);
}
