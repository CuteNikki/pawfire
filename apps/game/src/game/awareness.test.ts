import { expect, test } from 'bun:test';
import * as THREE from 'three';

import type { Dance, Emote } from '@campfire/shared';

import { Awareness, type Notice, type Person } from './awareness';
import { DONE } from './skewer';

/** Somebody who only does what a test says. */
function person(x: number, z = 0) {
  const root = new THREE.Object3D();
  root.position.set(x, 0, z);
  const cat = {
    root,
    notice: null as Notice | null,
    isBurning: false,
    sinking: null as number | null,
    currentEmote: null as Emote | null,
    isTalking: false,
    dance: null as Dance | null,
    joint: () => new THREE.Matrix4().setPosition(x, 0.8, z),
  };
  const angler = {
    phase: null as string | null,
    caught: null as object | null,
    time: 0,
    carried: null,
    spot: root.position,
  };
  const skewer = {
    phase: null as string | null,
    time: 0,
    stage: 'golden',
    bond: null as { cat: object; gave: boolean } | null,
    at: root.position,
  };
  return { cat, angler, skewer, pose: { speed: 0 } };
}
type Actor = ReturnType<typeof person>;

/** What everyone feels at some point during so many seconds. */
function watch(awareness: Awareness, people: Record<string, Actor>, seconds: number) {
  const felt: Record<string, Set<string>> = {};
  for (let time = 0; time < seconds; time += 1 / 30) {
    awareness.update(1 / 30, time * 1000, new Map(Object.entries(people)) as unknown as Map<string, Person>);
    for (const [id, { cat }] of Object.entries(people)) {
      felt[id] ??= new Set();
      if (cat.notice) felt[id].add(cat.notice.feeling);
    }
  }
  return felt;
}

test('those close by are happy with whoever caught something, for a while', () => {
  const people = { fisher: person(0), friend: person(2), far: person(40) };
  const awareness = new Awareness();
  watch(awareness, people, 1);
  Object.assign(people.fisher.angler, { phase: 'carry', caught: { kind: 'perch', size: 20, style: 0 } });
  const felt = watch(awareness, people, 2);
  expect([...(felt.friend ?? [])]).toEqual(['delighted']);
  expect(felt.fisher?.size).toBe(0);
  expect(felt.far?.size).toBe(0);
  people.fisher.angler.time = 60;
  watch(awareness, people, 5);
  expect(people.friend.cat.notice).toBeNull();
});

test('nobody who sleeps or does something else takes notice', () => {
  const people = { waver: person(0), sleeper: person(1), dancer: person(-1), sitter: person(0, 1) };
  people.waver.cat.currentEmote = 'wave';
  people.sleeper.cat.currentEmote = 'sleep';
  people.dancer.cat.currentEmote = 'dance';
  people.sitter.cat.currentEmote = 'sit';
  const felt = watch(new Awareness(), people, 2);
  expect(felt.sleeper?.size).toBe(0);
  expect(felt.dancer?.size).toBe(0);
  expect([...(felt.sitter ?? [])]).toContain('glad');
});

test('whoever is offered food can hardly wait, and whoever gave it hopes that they like it', () => {
  const people = { giver: person(0), taker: person(1) };
  const awareness = new Awareness();
  people.giver.skewer.phase = 'hold';
  awareness.offer('giver', 'taker', 10);
  const offered = watch(awareness, people, 1);
  expect([...(offered.taker ?? [])]).toEqual(['hungry']);
  expect([...(offered.giver ?? [])]).toEqual(['glad']);

  Object.assign(people.giver.skewer, { phase: null, bond: { cat: people.taker.cat, gave: true } });
  Object.assign(people.taker.skewer, { phase: 'eat', time: 1, bond: { cat: people.giver.cat, gave: false } });
  watch(awareness, people, 0.1);
  expect(people.giver.cat.notice?.feeling).toBe('hopeful');
  people.taker.skewer.time = DONE + 0.1;
  watch(awareness, people, 0.1);
  expect(people.giver.cat.notice?.feeling).toBe('delighted');
  expect(people.taker.cat.notice?.feeling).toBe('glad');
});

test('whoever walks up is greeted, but not those who were there all along', () => {
  const people = { here: person(0), there: person(1) };
  const awareness = new Awareness();
  expect(watch(awareness, people, 1).here?.size).toBe(0);
  const next = person(2);
  next.pose.speed = 3;
  expect([...(watch(awareness, { ...people, next }, 1).here ?? [])]).toEqual(['glad']);
});

test('whoever comes later sees others look at a dance at the same moments', () => {
  const people = () => {
    const both = { dancer: person(0), friend: person(2) };
    Object.assign(both.dancer.cat, { currentEmote: 'dance', dance: { seed: 5, since: 0 } });
    return both;
  };
  const screens = [0, 7.3].map((from) => ({ from, people: people(), awareness: new Awareness() }));
  let looked = 0;
  for (let time = 0; time < 60; time += 1 / 30) {
    for (const { from, people, awareness } of screens)
      if (time >= from)
        awareness.update(1 / 30, time * 1000, new Map(Object.entries(people)) as unknown as Map<string, Person>);
    // The first look after coming takes a moment
    if (time < 9) continue;
    const [first, second] = screens.map(({ people }) => people.friend.cat.notice);
    expect(second?.about).toBe(first?.about);
    if (!first || !second) continue;
    expect(second.time).toBeCloseTo(first.time, 0);
    looked++;
  }
  expect(looked).toBeGreaterThan(100);
});
