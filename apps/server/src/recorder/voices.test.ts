import { expect, test } from 'bun:test';

import { RATE, REMEMBERED, toWav, Voices } from './voices';

/** Someone who says the same number all the time is easy to find again. */
function listening() {
  const clock = { now: 0 };
  const voices = new Voices(() => clock.now);
  /** In pieces of a tenth of a second, as they come. */
  const say = (who: string, seconds: number, value: number) => {
    for (let i = 0; i < seconds * 10; i++) {
      clock.now += 100;
      voices.hear(who, new Int16Array(RATE / 10).fill(value));
    }
  };
  return { clock, voices, say };
}

test('only the last minute is remembered', () => {
  const { clock, voices, say } = listening();
  say('anna', 90, 5);
  voices.goOn();
  expect(voices.secondsOf('anna')).toBeCloseTo(60, 0);
  clock.now += REMEMBERED - 10_000;
  voices.goOn();
  expect(voices.secondsOf('anna')).toBeCloseTo(10, 0);
  clock.now += 10_000;
  expect(voices.goOn()).toEqual([]);
  expect(voices.secondsOf('anna')).toBe(0);
});

test('nothing is left of those who go, or whose microphone is off', () => {
  const { voices, say } = listening();
  say('anna', 5, 5);
  say('ben', 5, 0);
  expect(voices.secondsOf('ben')).toBe(0);
  voices.forget('anna');
  expect(voices.secondsOf('anna')).toBe(0);
});

test('a report has what only they said, a minute before and after it', () => {
  const { voices, say } = listening();
  say('anna', 30, 1);
  say('anna', 60, 2);
  say('ben', 1, 9);
  voices.report('one', ['anna']);
  say('anna', 59, 3);
  expect(voices.goOn()).toEqual([]);
  // Even if they are gone by now
  voices.forget('anna');
  say('ben', 1, 9);
  const [done, ...more] = voices.goOn();
  expect(more).toEqual([]);
  expect(done?.id).toBe('one');
  const sound = done?.sound ?? new Int16Array();
  expect(sound.length / RATE).toBeGreaterThan(118);
  expect(sound.length / RATE).toBeLessThanOrEqual(120);
  expect([...new Set(sound)].toSorted()).toEqual([0, 2, 3]);
  expect(voices.goOn()).toEqual([]);
});

test('pauses stay, and those who said nothing have no sound', () => {
  const { clock, voices, say } = listening();
  say('anna', 1, 7);
  clock.now += 3000;
  say('anna', 1, 7);
  voices.report('one', ['anna', 'anna in the party']);
  voices.report('two', ['ben']);
  clock.now += REMEMBERED;
  const [one, two] = voices.goOn();
  expect((one?.sound?.length ?? 0) / RATE).toBeCloseTo(5, 1);
  expect(one?.sound?.[RATE * 2.5]).toBe(0);
  expect(two).toEqual({ id: 'two', sound: null });
});

test('two at once are not louder than there are numbers for', () => {
  const { clock, voices } = listening();
  for (const who of ['anna', 'anna in the party']) voices.hear(who, new Int16Array(RATE / 10).fill(30_000));
  voices.report('one', ['anna', 'anna in the party']);
  clock.now += REMEMBERED;
  expect(voices.goOn()[0]?.sound?.[0]).toBe(32_767);
});

test('it is a file that browsers can play', () => {
  const wav = toWav(new Int16Array([1, -1]));
  const text = (from: number, to: number) => new TextDecoder().decode(wav.slice(from, to));
  expect([text(0, 4), text(8, 16), text(36, 40), wav.length]).toEqual(['RIFF', 'WAVEfmt ', 'data', 48]);
  const view = new DataView(wav.buffer);
  expect([view.getUint32(24, true), view.getUint32(40, true), view.getInt16(46, true)]).toEqual([RATE, 4, -1]);
});
