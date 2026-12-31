type Grid = Float32Array | Float64Array | Int32Array;

/**
 * What takes the longest to work out for an island, in the order it's needed. An empty one is filled while an island is made.
 * With a full one, making the same island again is quick, such as after a worker has made it.
 */
export class Grids {
  readonly areKnown: boolean;
  private at = 0;

  constructor(readonly all: Grid[] = []) {
    this.areKnown = all.length > 0;
  }

  /** The next one, which is a new one if it isn't known. */
  next<Kind extends Grid>(make: () => Kind) {
    return (this.all[this.at++] ??= make()) as Kind;
  }
}
