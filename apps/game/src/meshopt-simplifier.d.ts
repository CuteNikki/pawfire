/** What the game uses of it, as `@types/three` doesn't have it yet. */
declare module 'three/addons/libs/meshopt_simplifier.module.js' {
  export const MeshoptSimplifier: {
    readonly ready: Promise<void>;
    /** Fewer triangles between some of the same corners, and how far that is from the shape, as a share of its size. */
    simplify(
      index: Uint32Array,
      positions: Float32Array,
      stride: number,
      target: number,
      error: number,
      flags?: readonly 'LockBorder'[],
    ): [index: Uint32Array, error: number];
    /** The same, but what else the corners know counts too, each part as much as its weight says. */
    simplifyWithAttributes(
      index: Uint32Array,
      positions: Float32Array,
      stride: number,
      attributes: Float32Array,
      attributesStride: number,
      weights: number[],
      locked: Uint8Array | null,
      target: number,
      error: number,
      flags?: readonly 'LockBorder'[],
    ): [index: Uint32Array, error: number];
  };
}
