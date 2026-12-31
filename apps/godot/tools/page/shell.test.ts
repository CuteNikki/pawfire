import { createContext, runInContext } from 'node:vm';
import { expect, test } from 'bun:test';

/** What the page runs before anything else, with a browser that has this instead of its place to keep things. */
async function begin(browsers: PropertyDescriptor) {
  const page = await Bun.file(`${import.meta.dir}/shell.html`).text();
  const [, first = ''] = /<script>(.*?)<\/script>/s.exec(page) ?? [];
  const window = {};
  const context = createContext(window);
  runInContext('globalThis.window = globalThis', context);
  Object.defineProperty(window, 'localStorage', { configurable: true, ...browsers });
  runInContext(first, context);
  return runInContext('localStorage', context) as Storage;
}

test.each([
  [
    'refuses',
    {
      get() {
        throw new DOMException('Access is denied for this document.', 'SecurityError');
      },
    },
  ],
  ['has none', { value: null }],
])('a browser that %s to keep anything still has it while the page is open', async (_, browsers) => {
  const kept = await begin(browsers);
  expect(kept.getItem('campfire:look')).toBeNull();
  kept.setItem('campfire:look', '{"name":"Hazel"}');
  expect(kept.getItem('campfire:look')).toBe('{"name":"Hazel"}');
  kept.removeItem('campfire:look');
  expect(kept.getItem('campfire:look')).toBeNull();
});

test('all others keep it themselves', async () => {
  const value = { getItem: () => 'theirs' };
  expect(await begin({ value })).toBe(value as unknown as Storage);
});

/** The page's loading screen with a clock of our own, as the game and what makes the shaders talk to it. */
async function load() {
  const page = await Bun.file(`${import.meta.dir}/shell.html`).text();
  const last = page.slice(page.lastIndexOf('<script>') + '<script>'.length, page.lastIndexOf('</script>'));
  // What comes after it is for text fields, and starts the game
  const own = last
    .slice(0, last.indexOf('// The real text fields'))
    .replace(/\$GODOT_CONFIG|\$GODOT_THREADS_ENABLED/g, '{}');
  const element = () => {
    const kept: Record<string, unknown> = {};
    const classes = new Set<string>();
    return {
      kept,
      textContent: '',
      isConnected: true,
      style: { transform: '', setProperty: (name: string, value: unknown) => (kept[name] = value) },
      classList: { add: (name: string) => classes.add(name), contains: (name: string) => classes.has(name) },
      addEventListener() {},
    };
  };
  const paw = element();
  const [words, again] = [element(), element()];
  const problem = Object.assign(element(), {
    hidden: true,
    querySelector: (what: string) => (what === 'p' ? words : again),
  });
  const elements: Record<string, ReturnType<typeof element>> = {
    loading: Object.assign(element(), { querySelector: () => paw }),
    start: element(),
    doing: element(),
    problem,
  };
  const shaders = { areComing: false, stops: false, part: 0 };
  let looks: (() => void) | null = null;
  let every = 0;
  let runsOut: (() => void) | null = null;
  let draws: ((now: number) => void) | null = null;
  const window = createContext({
    isOver: false,
    document: { getElementById: (id: string) => elements[id] },
    matchMedia: () => ({ matches: false }),
    addEventListener() {},
    performance: { now: () => 0 },
    setInterval: (look: () => void, after: number) => {
      looks = look;
      every = after;
    },
    clearInterval: () => (looks = null),
    setTimeout: (does: (...given: unknown[]) => void, _after: number, ...given: unknown[]) =>
      (runsOut = () => does(...given)),
    clearTimeout: () => (runsOut = null),
    console: { error() {} },
    requestAnimationFrame: (draw: (now: number) => void) => (draws = draw),
    pawfireShaders: shaders,
  });
  runInContext(`globalThis.window = globalThis;${own};Object.assign(globalThis, { loads, fail })`, window);
  return {
    game: window as {
      loads(loaded: number, total: number): void;
      fail(error: unknown): void;
      pawfireProgress(doing: string, island: number): void;
      pawfireWaits(isStill: boolean): void;
    },
    shaders,
    paw,
    look: () => looks?.(),
    every: () => every,
    draw(now: number) {
      const last = draws;
      draws = null;
      last?.(now);
    },
    said: () => elements.doing!.textContent,
    /** What it says went wrong, if anything did. */
    trouble: () => (problem.hidden ? '' : words.textContent),
    /** As if nothing came for as long as the page waits, and whether it does. */
    wait: () => runsOut?.(),
    light: () => Number(elements.loading!.kept['--part'] ?? 0),
  };
}

test('one number counts everything while it loads, and never goes back', async () => {
  const { game, shaders, look, said, light } = await load();
  const steps: [() => void, string][] = [
    [() => game.loads(50, 100), 'Loading the game'],
    [() => (shaders.part = 0.2), 'Loading the game'],
    [() => game.loads(100, 100), 'Starting the game'],
    [() => game.pawfireProgress('Putting up the camp', 0.5), 'Putting up the camp'],
    [() => game.pawfireProgress('Putting up the camp', 0.96), 'Putting up the camp'],
    // The game waits for these now
    [() => (shaders.part = 0.5), 'Putting up the camp'],
    [() => game.pawfireProgress('Preparing shaders', 0), 'Preparing shaders'],
    [() => (shaders.part = 0.4), 'Preparing shaders'],
    [() => (shaders.part = 1), 'Preparing shaders'],
  ];
  let before = 0;
  for (const [step, words] of steps) {
    step();
    look();
    const [, doing, far] = /^(.*), (\d+)%$/.exec(said()) ?? [];
    expect(doing).toBe(words);
    expect(Number(far)).toBeGreaterThanOrEqual(before);
    expect(Number(far)).toBe(Math.min(Math.floor(light() * 100), 99));
    before = Number(far);
  }
  expect(before).toBeGreaterThan(90);
  game.pawfireWaits(true);
  expect(light()).toBe(1);
});

test('the number only goes on now and then, as each time waits for the graphics card', async () => {
  const { game, shaders, look, said, every } = await load();
  expect(every()).toBeGreaterThanOrEqual(400);
  game.pawfireProgress('Putting up the camp', 0.1);
  const before = said();
  for (let i = 2; i < 10; i++) {
    shaders.part = i / 10;
    game.pawfireProgress('Putting up the camp', i / 10);
    expect(said()).toBe(before);
  }
  look();
  expect(said()).not.toBe(before);
});

test('shaders are never further than the game itself, which is what takes long on a slow line', async () => {
  const { game, shaders, look, light } = await load();
  shaders.part = 1;
  game.loads(20, 100);
  look();
  expect(light()).toBeLessThan(0.25);
  game.loads(100, 100);
  look();
  expect(light()).toBeGreaterThan(0.85);
});

test('the page says so if nothing comes anymore, until something does or for good', async () => {
  const { game, wait, trouble } = await load();
  game.loads(20, 100);
  expect(trouble()).toBe('');
  wait();
  expect(trouble()).toContain('connection');
  game.loads(21, 100);
  expect(trouble()).toBe('');
  game.fail(new Error('Failed loading file'));
  expect(trouble()).toContain('connection');
  game.loads(22, 100);
  expect(trouble()).toContain('connection');

  const whole = await load();
  whole.game.loads(100, 100);
  whole.wait();
  expect(whole.trouble()).toBe('');
});

test('the paw that waits for a press is drawn picture by picture', async () => {
  const { game, paw, draw } = await load();
  game.pawfireWaits(false);
  const sizes = [0, 600, 1100, 1600, 2600].map((now) => {
    draw(now);
    return Number(/scale\((.*)\)/.exec(paw.style.transform)?.[1]);
  });
  expect(sizes.map((size) => size.toFixed(2))).toEqual(['1.00', '1.00', '1.05', '1.10', '1.00']);
});

/** A text field that the page puts on top of one of the game's, and what it tells the game. */
async function coverField(stays: boolean) {
  const page = await Bun.file(`${import.meta.dir}/shell.html`).text();
  const fields = page.slice(page.indexOf('// The real text fields'), page.indexOf('window.pawfireFields = '));
  const told: unknown[][] = [];
  const element = () => Object.assign(new EventTarget(), { value: '', selectionStart: 0, selectionEnd: 0 });
  const window = createContext({
    document: { getElementById: element, createElement: element, body: { append() {} } },
    pawfireHeard: (...what: unknown[]) => told.push(what),
  });
  runInContext('globalThis.window = globalThis', window);
  runInContext(fields, window);
  const cover = runInContext('cover', window) as (about: object) => { element: ReturnType<typeof element> };
  const field = cover({ id: 1, name: 'Chat message', text: 'hello', stays }).element;
  const type = (inputType: string, value: string) => {
    for (const kind of ['beforeinput', 'input']) {
      if (kind === 'input') field.value = value;
      field.dispatchEvent(Object.assign(new Event(kind), { inputType }));
    }
  };
  return { field, told, type };
}

test("a phone's keyboard can't undo anything in the chat, as that may have been for somebody else", async () => {
  const { field, told, type } = await coverField(true);
  type('insertText', 'hello you');
  expect(told).toEqual([[1, 'text', 'hello you', 0]]);
  for (const undoes of ['historyUndo', 'historyRedo']) type(undoes, 'a secret');
  expect(told).toHaveLength(1);
  expect(field.value).toBe('hello');
});

test('it can in all other fields', async () => {
  const { told, type } = await coverField(false);
  type('historyUndo', 'Hazel');
  expect(told).toEqual([[1, 'text', 'Hazel', 0]]);
});
