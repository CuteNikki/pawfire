import type * as THREE from 'three';

import type { Game } from '@/game/game';
import type { Settings } from '@/settings';

/** Takes something out of the game. What it returns puts it back. */
type LeaveOut = () => () => void;

/** Everything whose cost is worth knowing, and how to do without it. */
export function partsOf(game: Game): { name: string; leaveOut: LeaveOut }[] {
  const [world, sky, labels, renderer] = [game['world'], game['sky'], game['labels'], game['renderer']];
  const { island, decorations, particles, creatures, boards } = world;
  const others = [...game['others'].values()];
  const parties = [...decorations['parties'].values()].filter(({ root }) => root.visible);

  const gone =
    (...roots: THREE.Object3D[]): LeaveOut =>
    () => {
      const from = roots.map((root) => root.parent);
      for (const root of roots) root.removeFromParent();
      return () => roots.forEach((root, i) => from[i]?.add(root));
    };
  /** At once, without the wait for new shaders that there is while playing. */
  const change = (settings: Settings) => {
    game['lit'] = null;
    game.setSettings(settings);
  };
  const without =
    (left: Partial<Settings>): LeaveOut =>
    () => {
      const before = game['settings'];
      change({ ...before, ...left });
      return () => change(before);
    };
  /** Something that isn't worked out, while it can still be seen. */
  const still =
    <Update extends (...args: never[]) => void>(owner: { update: Update }): LeaveOut =>
    () => {
      const { update } = owner;
      owner.update = (() => undefined) as unknown as Update;
      return () => {
        owner.update = update;
      };
    };
  const all =
    (...each: LeaveOut[]): LeaveOut =>
    () => {
      const back = each.map((leaveOut) => leaveOut());
      return () => back.forEach((putBack) => putBack());
    };

  return [
    { name: 'nothing, which shows how exact these are', leaveOut: () => () => undefined },
    { name: 'other players', leaveOut: gone(...others.map(({ cat }) => cat.root)) },
    {
      name: 'names above heads',
      leaveOut: all(still(labels), () => {
        labels.element.style.display = 'none';
        return () => {
          labels.element.style.display = '';
        };
      }),
    },
    { name: 'all shadows', leaveOut: without({ shadows: 'off' }) },
    { name: 'shadows of what moves', leaveOut: without({ shadows: 'static' }) },
    { name: 'outlines', leaveOut: without({ outlines: false }) },
    {
      name: 'half of the pixels',
      leaveOut: () => {
        const ratio = renderer.getPixelRatio();
        renderer.setPixelRatio(ratio * Math.SQRT1_2);
        return () => renderer.setPixelRatio(ratio);
      },
    },
    { name: 'plants', leaveOut: gone(island.plants.root) },
    { name: 'trees and rocks', leaveOut: gone(...island['trees'].map(({ root }) => root)) },
    { name: 'ground', leaveOut: gone(island['terrain'].root) },
    { name: 'sea', leaveOut: gone(island['sea'].mesh) },
    { name: 'puddles', leaveOut: gone(island['puddles'].mesh) },
    { name: 'decorations', leaveOut: gone(decorations.root) },
    {
      name: 'fairy lights',
      leaveOut: gone(...parties.flatMap(({ lights }) => (lights ? [lights.root] : []))),
    },
    { name: 'particles', leaveOut: all(gone(particles.root), still(particles)) },
    { name: 'animals', leaveOut: all(gone(creatures.root), still(creatures)) },
    { name: 'tables', leaveOut: gone(boards.root) },
    { name: 'sky', leaveOut: gone(sky['dome']) },
    { name: 'clouds', leaveOut: gone(sky.clouds.root) },
    {
      name: 'northern lights',
      leaveOut: all(still(sky['lights']), () => {
        const { root } = sky['lights'];
        root.visible = false;
        return () => {
          root.visible = true;
        };
      }),
    },
    { name: 'lights of fires and lamps', leaveOut: gone(island.fireLight.light, game['lampLights'].root) },
    {
      name: 'everything there is to see',
      leaveOut: gone(...game['scene'].children.filter((child) => !('isLight' in child))),
    },
  ];
}
