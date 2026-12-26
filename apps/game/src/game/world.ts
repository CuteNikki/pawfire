import * as THREE from 'three';

import { Boards } from './boards';
import { Creatures } from './creatures';
import { Decorations } from './decorations';
import { Island } from './island';
import { Particles, type Feet } from './particles';
import { findRoofs } from './precipitation';
import { forgetFires } from './settled';

/** Everything that belongs to one island, and is made anew for the next one. */
export class World {
  readonly root = new THREE.Group();
  readonly island = new Island();
  readonly creatures = new Creatures(this.island.plants.flowers);
  readonly decorations = new Decorations(this.island.air);
  readonly boards = new Boards();
  readonly particles: Particles;

  constructor(feet: Feet) {
    this.particles = new Particles(this.island.plants, feet);
    findRoofs();
    forgetFires();
    this.root.add(this.island.root, this.creatures.root, this.particles.root, this.decorations.root, this.boards.root);
  }

  dispose() {
    this.root.removeFromParent();
    for (const part of [this.creatures, this.particles, this.decorations, this.boards, this.island]) part.dispose();
  }
}
