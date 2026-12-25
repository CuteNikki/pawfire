import * as THREE from 'three';

import { between, surfaceAt } from '@campfire/shared';

import { smooth } from './cat-poses';
import { Daylight } from './daylight';
import { land } from './here';
import { depthInPuddle } from './puddles';
import { Quiet } from './quiet';
import type { Splashes } from './splash';
import { isLine, makeOutline, OUTLINE_WIDTH, toon } from './toon';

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

/** How often it looks how much of it is in a puddle, which fills up and dries slowly, in seconds. */
const LOOKS = 0.5;
/** How hard it hits the water, from 0 to 1. */
const SPLASH = 0.08;
/** It's in the sea if it lies lower than this, and on the ground if it's this close to that, in metres. */
const SEA = 0.03;
const ON = 0.1;
/** Where it can touch the water, as parts of its length from its middle. */
const TOUCHES = [-0.42, 0, 0.42] as const;
/** How far rings are from there at most, in metres. */
const STRAY = 0.07;
/** Rings on the water once it's down: when, in seconds after that, and how wide they get, in metres. */
const RIPPLES = [
  { at: 0.3, wide: 0.3 },
  { at: 0.75, wide: 0.24 },
  { at: 1.4, wide: 0.18 },
] as const;

/** Lets what's in a puddle shine through its water, with a line where it comes out. `wet` is how far in it is, in metres. */
function dip(material: THREE.Material, shows: number) {
  const before = material.onBeforeCompile.bind(material);
  material.transparent = true;
  material.onBeforeCompile = (shader, renderer) => {
    before(shader, renderer);
    shader.uniforms.mirror = Daylight.mirror;
    shader.vertexShader = `attribute float wet;\nvarying float into;\n${shader.vertexShader}`.replace(
      'void main() {',
      'void main() {\n  into = wet;',
    );
    shader.fragmentShader = `varying float into;\nuniform vec3 mirror;\n${shader.fragmentShader}`.replace(
      '#include <opaque_fragment>',
      `#include <opaque_fragment>
      float soft = fwidth(into) + 0.002;
      gl_FragColor.a = mix(1.0, ${shows.toFixed(2)}, smoothstep(-soft, soft, into));
      float shore = 1.0 - smoothstep(0.012, 0.012 + soft, abs(into));
      gl_FragColor = mix(gl_FragColor, vec4(mirror, 1.0), shore * 0.7);`,
    );
  };
  material.customProgramCacheKey = () => `dip ${shows} ${material.type}`;
  return material;
}
/** Drawn after the puddles, as everything that can be seen through is. */
const LYING = { surface: dip(toon({ vertexColors: true }), 0.5), line: dip(makeOutline(OUTLINE_WIDTH * 0.6), 0.32) };

/** Something long and thin along z that somebody dropped: it falls over, lies there for a while, and disappears. */
export class Litter {
  readonly root = new Quiet();
  private age = 0;
  private looked = Infinity;
  private parts: THREE.Mesh<THREE.BufferGeometry>[] = [];
  private middle: number;
  private long: number;
  /** How many of its ripples there were. */
  private ripples = 0;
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
    this.middle = (start + end) / 2;
    this.long = end - start;
    shown.traverse((part) => {
      if (!(part instanceof THREE.Mesh)) return;
      const line = isLine(part);
      // The same shape, but every one is wet somewhere else
      const own = new THREE.BufferGeometry().copy(part.geometry);
      own.setAttribute(
        'wet',
        new THREE.BufferAttribute(new Float32Array(own.getAttribute('position').count).fill(-1), 1),
      );
      part.geometry = own;
      part.material = line ? LYING.line : LYING.surface;
      part.renderOrder = line ? 0.1 : 0;
      this.parts.push(part);
    });
    held.updateWorldMatrix(true, false);
    held.localToWorld(this.from.set(0, 0, (start + end) / 2));
    held.getWorldQuaternion(this.turnedFrom);

    const way = Z.clone().applyQuaternion(this.turnedFrom).setY(0);
    if (way.lengthSq() < 1e-4) way.copy(Z);
    way.normalize();
    this.to.copy(this.from).addScaledVector(way, DRIFT);
    const heightAt = (along: number) => {
      const { x, z } = this.to.clone().addScaledVector(way, along);
      // It floats in the sea, and lies on the ground of puddles
      return Math.max(0, surfaceAt(land, x, z, this.from.y, 0).height);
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

  get isGone() {
    return this.age >= LIES + GOES;
  }

  /** Whether any of it is in the water. */
  get isWet() {
    return this.touching().length > 0;
  }

  update(seconds: number) {
    this.age += seconds;
    this.place();
    this.looked += seconds;
    if (!this.isDown || this.looked < LOOKS) return;
    this.looked = 0;
    for (const { geometry } of this.parts) {
      const places = geometry.getAttribute('position');
      const wet = geometry.getAttribute('wet');
      for (let i = 0; i < places.count; i++) {
        const { x, z } = this.at(places.getZ(i) - this.middle);
        wet.setX(i, depthInPuddle(x, z));
      }
      wet.needsUpdate = true;
    }
  }

  /** What it does to the water since the last time: it splashes, and then there are a few rings. */
  stir(splashes: Splashes) {
    const since = this.age - this.falls;
    if (since < 0 || this.ripples > RIPPLES.length) return;
    const ripple = RIPPLES[this.ripples - 1];
    if (ripple && since < ripple.at) return;
    this.ripples++;
    for (const { x, y, z } of this.touching()) {
      // No two of them are the same
      const [aside, ahead] = [between(Math.random, -STRAY, STRAY), between(Math.random, -STRAY, STRAY)];
      if (ripple) splashes.ring(x + aside, z + ahead, ripple.wide * between(Math.random, 0.6, 1.3), y);
      else splashes.puddle({ x, y, z }, SPLASH);
    }
  }

  dispose() {
    for (const { geometry } of this.parts) geometry.dispose();
  }

  /** The spots of it that are in a puddle or in the sea. */
  private touching() {
    return TOUCHES.map((part) => this.at(part * this.long)).filter(
      ({ x, y, z }) => y < SEA || (land.terrainHeight(x, z) > y - ON && depthInPuddle(x, z) > 0),
    );
  }

  /** Where a part of it lies in the end, so far from its middle. */
  private at(along: number) {
    return Z.clone().applyQuaternion(this.turnedTo).multiplyScalar(along).add(this.to);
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
