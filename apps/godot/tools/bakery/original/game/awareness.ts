import type * as THREE from 'three';

// Only what the shapes here say about it
export type Feeling =
  'curious' | 'glad' | 'delighted' | 'thrilled' | 'amused' | 'hopeful' | 'hungry' | 'worried' | 'sorry' | 'startled';

/** What has someone's attention. */
export interface Notice {
  feeling: Feeling;
  /** Where that is, in the world. */
  at: THREE.Vector3;
  /** From 0 to 1, how hard it is to sit still. */
  joy: number;
  /** For how long it has, in seconds. */
  time: number;
  /** A number for what it is, to react to it in the same way on every screen. */
  about: number;
}
