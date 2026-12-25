import * as THREE from 'three';

import { surfaceAt } from '@campfire/shared';

import { smooth } from './cat-poses';
import { land } from './here';
import { isInPuddle, puddleAbove } from './puddles';
import { Quiet } from './quiet';

const GRAVITY = 9;
/** How far it hops up again once it hits the ground, in metres, and for how long, in seconds. */
const HOP = { high: 0.035, lasts: 0.17 };
/** How far it flies on, in the way it pointed, in metres. */
const DRIFT = 0.16;
/** How long it lies there, and how long it takes to disappear, in seconds. */
const LIES = 14;
const GOES = 0.7;
/** Ends that lie further apart than this in height, in metres, are on both sides of an edge. */
const EDGE = 0.35;
const Z = new THREE.Vector3(0, 0, 1);

/** Something long and thin along z that somebody dropped: it falls over, lies there for a while, and disappears. */
export class Litter {
  readonly root = new Quiet();
  private age = 0;
  private falls: number;
  private from = new THREE.Vector3();
  private to = new THREE.Vector3();
  private turnedFrom = new THREE.Quaternion();
  private turnedTo = new THREE.Quaternion();

  /** `held` is what it looked like in someone's paw, from `start` to `end` along its z, and `thick` to its middle. */
  constructor(held: THREE.Object3D, start: number, end: number, thick: number) {
    const shown = held.clone();
    const half = (end - start) / 2;
    shown.position.set(0, 0, -(start + end) / 2);
    shown.quaternion.identity();
    this.root.add(shown);
    held.updateWorldMatrix(true, false);
    held.localToWorld(this.from.set(0, 0, (start + end) / 2));
    held.getWorldQuaternion(this.turnedFrom);

    const way = Z.clone().applyQuaternion(this.turnedFrom).setY(0);
    if (way.lengthSq() < 1e-4) way.copy(Z);
    way.normalize();
    this.to.copy(this.from).addScaledVector(way, DRIFT);
    const heightAt = (along: number) => {
      const { x, z } = this.to.clone().addScaledVector(way, along);
      const { height, prop } = surfaceAt(land, x, z, this.from.y, 0);
      // It floats, in the sea and in puddles
      return Math.max(0, height + (prop ? 0 : puddleAbove(x, z)));
    };
    const [back, front] = [heightAt(-half), heightAt(half)];
    const middle = heightAt(0);
    const isLevel = Math.abs(front - back) > EDGE;
    this.to.y = (isLevel ? middle : Math.max(middle, (front + back) / 2)) + thick;
    if (!isLevel) way.setY((front - back) / (half * 2)).normalize();
    this.turnedTo.setFromUnitVectors(Z, way);
    this.falls = Math.sqrt((2 * Math.max(0.01, this.from.y - this.to.y)) / GRAVITY);
    this.place();
  }

  /** Whether it has hit the ground. */
  get isDown() {
    return this.age >= this.falls;
  }

  /** Whether it ends up in a puddle. */
  get isWet() {
    return isInPuddle(this.to.x, this.to.z);
  }

  get isGone() {
    return this.age >= LIES + GOES;
  }

  update(seconds: number) {
    this.age += seconds;
    this.place();
  }

  private place() {
    const { root, age, falls, from, to } = this;
    const part = Math.min(1, age / falls);
    root.position.lerpVectors(from, to, part);
    root.position.y = from.y + (to.y - from.y) * part ** 2;
    // One end hits the ground first
    const hop = Math.min(1, Math.max(0, (age - falls) / HOP.lasts));
    root.position.y += Math.sin(hop * Math.PI) * HOP.high;
    root.quaternion.slerpQuaternions(this.turnedFrom, this.turnedTo, part * 0.85 + hop * 0.15);
    root.scale.setScalar(Math.max(0.001, 1 - smooth(LIES, LIES + GOES, age)));
  }
}
