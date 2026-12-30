import { expect, test } from 'bun:test';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { icons } from 'lucide-react';

import {
  BAN_HOURS,
  CAMP_SIZES,
  CODE_LENGTH,
  DAY_LENGTH,
  FINDS,
  GAMES,
  HUB_PLAYERS,
  KEPT_LOOKS,
  MOST_FRIENDS,
  PARTY_SIZE,
  SPECIES,
} from '../../../../packages/shared/src';
import NAMES from '../lib/outfits.json';
import { OUTFITS_OF, PLACES } from '../lib/places';
import * as facts from './facts';
import * as features from './features';
import * as guide from './guide';
import * as help from './help';
import * as news from './news';
import * as rules from './rules';

const GAME = join(import.meta.dir, '../../../godot/game');
const PICTURES = join(import.meta.dir, '../../public/pictures');
const MINUTE = 60_000;

const { LIMITS } = facts;
const { CHAPTERS } = features;
const { COMMAND_GROUPS, CONTROLS, MARKS, SECTIONS, TIPS } = guide;
const QUESTIONS = help.QUESTION_GROUPS.flatMap(({ questions }) => questions);

const read = (file: string) => readFileSync(join(GAME, file), 'utf8');

/** What stands between the braces or brackets of a constant in one of the game's scripts. */
function constant(script: string, name: string) {
  const [, inside] = new RegExp(`^const ${name}\\b[^=]*= [{[]([\\s\\S]*?)^[}\\]]$`, 'm').exec(script) ?? [];
  if (!inside) throw new Error(`The game has no ${name} anymore`);
  return inside;
}

/** Every text in the content, wherever it is. */
function textsIn(value: unknown): string[] {
  if (typeof value === 'string') return [value];
  return value && typeof value === 'object' ? Object.values(value).flatMap(textsIn) : [];
}
const TEXTS = textsIn([facts, features, guide, help, news, rules].map((all) => ({ ...all })));

test('every id is there once', () => {
  const lists = [
    CHAPTERS,
    CONTROLS,
    SECTIONS,
    MARKS,
    COMMAND_GROUPS,
    TIPS,
    help.QUESTION_GROUPS,
    QUESTIONS,
    rules.RULES,
  ];
  for (const list of [...lists, rules.MEASURES, news.NEWS]) {
    const ids = list.map(({ id }) => id);
    expect(new Set(ids).size).toBe(ids.length);
    for (const id of ids) expect(id).toMatch(/^[a-z][a-z-]*$/);
  }
});

test('every icon exists', () => {
  for (const { icon } of [
    ...CHAPTERS,
    ...CONTROLS,
    ...SECTIONS,
    ...MARKS,
    ...TIPS,
    ...help.QUESTION_GROUPS,
    ...rules.RULES,
  ]) {
    expect(Object.keys(icons)).toContain(icon);
  }
});

test('every film is there', () => {
  for (const film of Object.keys(facts.FILMS)) {
    for (const ending of ['.av1.mp4', '.mp4', '.webp', '-small.av1.mp4', '-small.mp4'])
      expect(existsSync(join(PICTURES, `${film}${ending}`))).toBe(true);
  }
});

test('every place to dress someone at is there, for outfits that exist', () => {
  for (const place of PLACES)
    for (const time of ['day', 'night'])
      for (const ending of ['.av1.mp4', '.mp4', '.webp'])
        expect(existsSync(join(PICTURES, `place-${place}-${time}${ending}`))).toBe(true);
  const outfits = Object.values(OUTFITS_OF).flat();
  expect(new Set(outfits).size).toBe(outfits.length);
  for (const outfit of outfits) expect(Object.values(NAMES).flat()).toContain(outfit);
});

test('the pages are as long as they should be', () => {
  const isWithin = (count: number, least: number, most: number) => {
    expect(count).toBeGreaterThanOrEqual(least);
    expect(count).toBeLessThanOrEqual(most);
  };
  isWithin(CHAPTERS.length, 6, 8);
  for (const { points } of CHAPTERS) isWithin(points.length, 3, 6);
  isWithin(guide.FIRST_STEPS.length, 5, 6);
  isWithin(QUESTIONS.length, 16, 24);
  isWithin(rules.RULES.length, 6, 9);
  isWithin(news.NEWS.length, 6, 10);
});

test('the numbers are those of the game', () => {
  expect(LIMITS).toEqual({
    campFrom: Math.min(...CAMP_SIZES),
    campTo: Math.max(...CAMP_SIZES),
    bigIsland: HUB_PLAYERS,
    party: PARTY_SIZE,
    friends: MOST_FRIENDS,
    characters: KEPT_LOOKS,
    animals: SPECIES.length,
    catches: FINDS.length,
    codeLetters: CODE_LENGTH,
    dayMinutes: DAY_LENGTH / MINUTE,
  });
  // Those that are written out: four board games, and how long a ban lasts
  expect(GAMES).toEqual(['ticTacToe', 'connectFour', 'checkers', 'chess']);
  expect(BAN_HOURS).toEqual([1, 24, 24 * 7, 24 * 30, null]);
});

test('players have every command of the guide', () => {
  const script = read('net/chat/commands.gd');
  const commands = [...constant(script, 'COMMANDS').matchAll(/name = "([\w-]+)", short = "(\w*)"/g)];
  const emotes = [...constant(script, 'EMOTE_WORDS').matchAll(/(\w+) = "/g)].map(([, name]) => name);
  const staff = [...constant(script, 'STAFF').matchAll(/(\w+) = "/g)].map(([, name]) => name);
  expect(staff).toContain('fly');

  for (const { name, usage } of COMMAND_GROUPS.flatMap((group) => group.commands)) {
    const command = commands.find(([, called]) => called === name);
    expect(command !== undefined || emotes.includes(name)).toBe(true);
    expect(staff).not.toContain(name);
    expect([name, command?.[2]]).toContain(usage.slice(1).split(' ')[0]);
  }
});

test('the keyboard has every key of the game', () => {
  const FOR_STAFF = ['fly', 'hide'];
  const keys = [...constant(read('ui/keys.gd'), 'USUAL').matchAll(/&"(\w+)": KEY_(\w+)/g)];
  expect(keys.length).toBeGreaterThan(FOR_STAFF.length);

  const shown = CONTROLS.find(({ id }) => id === 'keyboard')?.rows.flatMap((row) =>
    row.keys.map((key) => key.toUpperCase()),
  );
  for (const [, action = '', key] of keys) {
    if (FOR_STAFF.includes(action)) expect(shown).not.toContain(key);
    else expect(shown).toContain(key);
  }
});

test("the phone's table has every button of the game", () => {
  const LOOKS: Record<string, string> = {
    users: 'Number of players',
    flame: 'Flame',
    smile: 'Smiley',
    'message-circle': 'Speech bubble',
    menu: 'Three lines',
    snowflake: 'Snowflake',
    'chevrons-up': 'Arrow up',
    'chevrons-down': 'Arrow down',
  };
  const icons = [...read('ui/hud/hud.gd').matchAll(/(?:HudButton\.of|button\.call)\(&"([\w-]+)"/g)].map(
    ([, icon = '']) => icon,
  );
  expect(icons.toSorted()).toEqual(Object.keys(LOOKS).toSorted());

  const shown = CONTROLS.find(({ id }) => id === 'phone')?.rows.flatMap(({ keys }) =>
    keys.map((key) => key.split(',')[0]),
  );
  for (const icon of icons) expect(shown).toContain(LOOKS[icon]);
});

test('the download page knows where the program keeps things', () => {
  const page = readFileSync(join(import.meta.dir, '../app/download/page.tsx'), 'utf8');
  const project = readFileSync(join(GAME, '../project.godot'), 'utf8');
  // With another name, or a folder of its own for the program, they would be somewhere else
  expect(project).toContain('config/name="Pawfire"');
  expect(project).not.toMatch(/^config\/(use_custom_user_dir|custom_user_dir_name)=/m);
  expect(readFileSync(join(GAME, '../boot/updates.gd'), 'utf8')).toContain('const FOLDER := "user://updates"');
  for (const folder of [
    '%APPDATA%\\\\Godot\\\\app_userdata',
    '~/Library/Application Support/Godot/app_userdata',
    '~/.local/share/godot/app_userdata',
  ])
    expect(page).toContain(folder);
});

test('the news have real dates, the newest first', () => {
  const dates = news.NEWS.map(({ date }) => date);
  for (const date of dates) expect(new Date(`${date}T00:00:00Z`).toISOString().slice(0, 10)).toBe(date);
  expect(dates).toEqual(dates.toSorted().toReversed());
});

test('the texts are written the way all of ours are', () => {
  for (const text of TEXTS) {
    expect(text).not.toMatch(/[\u2018\u2019\u201c\u201d\u2013\u2014\u2190-\u21ff!]|\p{Extended_Pictographic}/u);
    expect(text).not.toMatch(/godot/i);
    expect(text).toBe(text.trim());
  }
});
