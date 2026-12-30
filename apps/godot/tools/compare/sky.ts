// Time, weather, seasons, game rules and how a camp's sky goes on, for tests/sky.gd
import { picker, shared, write } from './write';

const {
  changeSky,
  correctSky,
  turnSeason,
  shiftSky,
  openSky,
  weatherAt,
  lightningAt,
  hasAurora,
  hourAt,
  daysAt,
  clockTime,
} = shared;
const { random, pick } = picker(7);
const HOUR = 3600_000;
const DAY = 24 * HOUR;
const START = Date.UTC(2026, 11, 27, 12);

const randoms = [0, 1, 7, 153, 123456789, 2 ** 31, 2 ** 32 - 1, 2 ** 32 + 5, -3].map((seed) => {
  const next = shared.createRandom(seed);
  return { seed, values: Array.from({ length: 50 }, next) };
});

const seasons = Array.from({ length: 365 * 12 }, (_, i) => {
  const date = new Date(2024, 0, 1 + i, 12);
  return [date.getFullYear(), date.getMonth() + 1, date.getDate(), shared.seasonOn(date)];
});

const weathers = [];
for (const season of shared.SEASONS) {
  for (const seed of [1, 987654, Math.floor(random() * 2 ** 31)]) {
    const weather = { picked: null, seed, length: shared.SPELL, spell: 0, since: 5000, auroras: 'rare' as const };
    const got = [];
    for (let i = 0; i < 3 * 288; i++) got.push(weatherAt(weather, season, i * shared.SPELL + 6000));
    weathers.push({ weather, season, got });
  }
}
const lightning = [];
for (const seed of [3, 1234567, 2 ** 31 - 5]) {
  const weather = {
    picked: 'storm' as const,
    seed,
    length: shared.SPELL,
    spell: 0,
    since: 0,
    auroras: 'rare' as const,
  };
  for (let i = 0; i < 400; i++) lightning.push({ seed, now: i * 3777, got: lightningAt(weather, i * 3777) });
}

const zones = [
  'Europe/Berlin',
  'America/New_York',
  'Asia/Kolkata',
  'Australia/Lord_Howe',
  'Pacific/Apia',
  'Africa/Casablanca',
  'UTC',
  'America/Sao_Paulo',
  'Asia/Kathmandu',
];
const hours = [];
for (const zone of zones)
  for (let i = 0; i < 300; i++) {
    const at = START + i * 37 * HOUR;
    hours.push([zone, at, shared.hourIn(zone, new Date(at))]);
  }

/** Changes one after the other, and what it's like after each. */
const stories = Array.from({ length: 40 }, () => {
  let now = Math.floor(random() * 1e6);
  let today = START + Math.floor(random() * 400) * DAY;
  const first = openSky(now, new Date(today), random);
  let sky = first;
  const steps = Array.from({ length: 60 }, () => {
    const passed = Math.floor(random() * pick([5000, 600_000, 9_000_000]));
    now += passed;
    today += passed;
    const kind = pick(['time', 'zone', 'weather', 'season', 'rule', 'correct', 'turn', 'shift']);
    let event: any = null;
    let shift = 0;
    if (kind === 'time') {
      event = { type: 'time' };
      if (random() < 0.7) event.hour = random() * 24;
      if (random() < 0.4) event.moves = random() < 0.5;
    } else if (kind === 'zone') event = { type: 'time', zone: pick(zones) };
    else if (kind === 'weather')
      event = { type: 'weather', change: pick([...shared.WEATHERS, 'stop', 'go', 'aurora']) };
    else if (kind === 'season') event = { type: 'season', change: pick([...shared.SEASONS, 'stop', 'go']) };
    else if (kind === 'rule') {
      event = {
        type: 'rule',
        ...pick([
          { rule: 'timeCycle', value: random() < 0.5 },
          { rule: 'weatherCycle', value: random() < 0.5 },
          { rule: 'seasonCycle', value: random() < 0.5 },
          { rule: 'dayMinutes', value: Math.ceil(random() * 100) },
          { rule: 'weatherMinutes', value: Math.ceil(random() * 100) },
          { rule: 'seasonDays', value: random() < 0.3 ? null : Math.ceil(random() * 9) },
          { rule: 'auroras', value: pick(shared.AURORAS) },
        ]),
      };
    } else if (kind === 'shift') shift = Math.floor(random() * 1000) - 500;
    const date = new Date(today);
    if (event) sky = changeSky(sky, event, now, date);
    else if (kind === 'correct') sky = correctSky(sky, now, date);
    else if (kind === 'turn') sky = turnSeason(sky, now, date);
    else sky = shiftSky(sky, shift);
    return {
      kind,
      event,
      shift,
      now,
      today,
      sky,
      weather: weatherAt(sky.weather, sky.season.season, now),
      hour: hourAt(sky.time, now),
      days: daysAt(sky.time, now),
      aurora: hasAurora(sky.time, now),
      clock: clockTime(hourAt(sky.time, now)),
      rules: shared.rulesOf(sky.time, sky.weather, sky.season),
    };
  });
  return { first, steps };
});

const rules = [];
for (const rule of [...shared.RULE_NAMES, 'nothing', 5, null]) {
  for (const value of [true, false, null, 0, 1, 2.5, 100, 101, 1440, 1441, 'rare', 'never', 'sometimes'])
    rules.push([rule, value, shared.parseRule(rule, value)]);
}

await write('sky', { randoms, seasons, weathers, lightning, hours, stories, rules });
