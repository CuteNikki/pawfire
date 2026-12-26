import { describe, expect, test } from 'bun:test';

import { DEFAULT_SETTINGS } from '@/settings';

import { summarize } from './frames';
import { AGAIN, findingsOf, textOf, type Report, type SceneResult } from './report';

const played = (gaps: number[]) =>
  summarize(
    gaps.map((gap) => ({ at: 0, gap, work: gap, page: 0, spent: [], shaders: 0, pictures: 0 })),
    1000 / 60,
  );
const times = (count: number, gap: number) => Array.from({ length: count }, () => gap);
const SMOOTH = times(200, 1000 / 60);

const ARRIVING = { slowest: 0, hitches: [], hitchCount: 0, tasks: [] };

const scene = (name: string, gaps = SMOOTH, change: Partial<SceneResult> = {}): SceneResult => ({
  name,
  loads: false,
  arriving: ARRIVING,
  played: played(gaps),
  flat: { all: 5, busy: 3 },
  drawn: {
    triangles: 1000,
    calls: 10,
    shadowTriangles: 0,
    shadowCalls: 0,
    memory: 100,
    shaders: 1,
    textures: 1,
    shapes: 1,
  },
  card: null,
  between: { events: 0, voices: 0, sound: null },
  arithmetic: 5,
  tasks: [],
  ...change,
});

const REPORT: Report = {
  at: '2026-12-26 20:00',
  build: 'test',
  machine: {
    browser: 'A browser',
    card: 'GeForce RTX 5070 Ti',
    api: 'WebGL 2.0',
    threads: 8,
    memory: null,
    page: [800, 600],
    screen: [800, 600],
    ratio: 1,
    touch: false,
    isSecure: true,
    clock: 0.1,
  },
  settings: DEFAULT_SETTINGS,
  pixels: [800, 600],
  loading: null,
  empty: played(SMOOTH),
  refresh: 1000 / 60,
  scenes: [scene('Camp'), scene('Night')],
  qualities: [],
  costs: [],
  answers: [20, 30, 25],
  errors: [],
  stopped: null,
};
const found = (change: Partial<Report>) => findingsOf({ ...REPORT, ...change }).join('\n');

describe('What the benchmark found', () => {
  test('is nothing where all is well', () => {
    expect(found({})).toBe('');
  });

  test('names the scene that is slow, but not on a screen that is no faster', () => {
    const scenes = [scene('Camp'), scene('Night', times(100, 40))];
    expect(found({ scenes })).toContain('in 1 of 2 scenes, least of all in "Night"');
    const slow = times(100, 1000 / 30);
    expect(found({ scenes: [scene('Camp', slow)], refresh: 1000 / 30, empty: played(slow) })).not.toContain('smoothly');
  });

  test('names those that stutter', () => {
    expect(found({ scenes: [scene('Camp'), scene('Night', [...SMOOTH, 300])] })).toContain('stutters in "Night"');
  });

  test('names the change that stops the game the longest, but not behind the loading screen', () => {
    const arriving = (slowest: number) => ({ ...ARRIVING, slowest });
    const scenes = [scene('Camp'), scene('Night', SMOOTH, { arriving: arriving(160) })];
    expect(found({ scenes })).toContain('once, for up to 160 ms at the beginning of "Night"');
    const [frames, flat] = [
      { fps: 60, low: 60 },
      { all: 5, busy: 3 },
    ];
    const qualities = [{ name: 'low', ...frames, flat, arriving: arriving(900) }];
    expect(found({ scenes, qualities })).toContain('2 times, for up to 900 ms at the beginning of the change to low');
    expect(found({ scenes: [scene('Island', SMOOTH, { loads: true, arriving: arriving(1500) })] })).toBe('');
  });

  test('tells pauses of the game from those of everything else', () => {
    const paused = (work: number) =>
      ['Camp', 'Night', 'Sea'].map((name) => {
        const gaps = [...times(200, 3), ...times(4, 15)];
        const frames = gaps.map((gap) => ({ at: 0, gap, work, page: 0, spent: [], shaders: 0, pictures: 0 }));
        return scene(name, [], { played: summarize(frames, 1000 / 360) });
      });
    expect(found({ scenes: paused(1) })).toContain("in 3 of 3 scenes that don't come from the game");
    expect(found({ scenes: paused(12) })).toBe('');
  });

  test('tells that the browser has no graphics card, no https, or saves power', () => {
    const { machine } = REPORT;
    expect(found({ machine: { ...machine, card: 'SwiftShader Device (Subzero)' } })).toContain('hardware acceleration');
    expect(found({ machine: { ...machine, isSecure: false } })).toContain('https');
    expect(found({ refresh: 1000 / 30 })).toContain('only shows 30 frames');
  });

  test('tells a hot device from a slow scene', () => {
    const [flat, first] = [{ all: 10, busy: 6 }, scene('Camp')];
    const again = (arithmetic: number) => scene(`Camp${AGAIN}`, SMOOTH, { flat, arithmetic });
    expect(found({ scenes: [first, again(8)] })).toContain('got slower');
    expect(found({ scenes: [first, again(5)] })).not.toContain('got slower');
  });

  test('tells where sounds break up', () => {
    const talking = (sound: number | null) => [scene('Talk', SMOOTH, { between: { events: 0, voices: 0, sound } })];
    expect(found({ scenes: talking(0.6) })).toContain('in "Talk", so sounds and voices break up');
    expect(found({ scenes: talking(0.99) })).toBe('');
  });

  test('tells where it stopped', () => {
    expect(found({ stopped: { at: 'Night', why: 'browser' } })).toContain('during "Night"');
    expect(found({ stopped: { at: 'Night', why: 'player' } })).toBe('');
  });
});

test('The report has everything in it, whatever is missing', () => {
  const text = textOf({ ...REPORT, costs: [{ name: 'sea', saves: { all: 1, busy: 0.5 }, apart: 0.2 }], answers: null });
  for (const part of ['GeForce RTX 5070 Ti', '## Night', 'sea', 'server: no answer']) expect(text).toContain(part);
  expect(textOf({ ...REPORT, scenes: [], empty: null })).toContain('Pawfire benchmark');
  expect(text).not.toMatch(/undefined|NaN|Infinity/);
});
