import { describe, expect, test } from 'bun:test';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import * as lucide from 'lucide-react';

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
  LIMITS as RULE_LIMITS,
  SPECIES,
} from '../../../../packages/shared/src';
import gameCommands from '../../../godot/tests/expected/command-list.json';
import NAMES from '../lib/outfits.json';
import { OUTFITS_OF, PLACES } from '../lib/places';
import prompts from '../lib/prompts.json';
import * as facts from './facts';
import * as features from './features';
import * as guide from './guide';
import * as help from './help';
import * as news from './news';
import * as rules from './rules';

const GAME = join(import.meta.dir, '../../../godot/game');
const PICTURES = join(import.meta.dir, '../../public/pictures');
const MINUTE = 60_000;

const { icons } = lucide;
const { LIMITS } = facts;
const { CHAPTERS } = features;
const { COMMAND_GROUPS, CONTROLS, MARKS, SECTIONS, TIPS } = guide;
const QUESTIONS = help.QUESTION_GROUPS.flatMap(({ questions }) => questions);

const read = (file: string) => readFileSync(join(GAME, file), 'utf8');

/** What stands between the braces or brackets of a constant in one of the game's scripts, on one line or several. */
function constant(script: string, name: string) {
  const inside = new RegExp(
    `^(?:const|static var) ${name}\\b[^=]*= [{[](?:(.*)[}\\]]$|([\\s\\S]*?)^[}\\]]$)`,
    'm',
  ).exec(script);
  if (!inside) throw new Error(`The game has no ${name} anymore`);
  return inside[1] ?? inside[2] ?? '';
}

/** A command as the game has it, or a part of one, see apps/godot/tests/command_list.gd. */
interface GameCommand {
  name: string;
  also: string[];
  rank: string;
  is_alone: boolean;
  is_optional: boolean;
  takes_name: boolean;
  words: Record<string, string>;
  words_also: Record<string, string>;
  subs: GameCommand[];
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
    const times = facts.BY_DAY_AND_NIGHT.some((name) => name === film) ? ['-day', '-night'] : [''];
    for (const time of times)
      for (const ending of ['.av1.mp4', '.mp4', '.webp', '-small.av1.mp4', '-small.mp4'])
        expect(existsSync(join(PICTURES, `${film}${time}${ending}`))).toBe(true);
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
  isWithin(CHAPTERS.length, 6, 10);
  for (const { points } of CHAPTERS) isWithin(points.length, 3, 6);
  isWithin(guide.FIRST_STEPS.length, 5, 6);
  isWithin(QUESTIONS.length, 16, 26);
  isWithin(rules.RULES.length, 6, 9);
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

describe('the chat commands are those of the game', () => {
  const ofGame = gameCommands.flatMap((group) => group.commands as GameCommand[]);
  const STAFF = ['moderator', 'developer'];
  // An emote as well, but with moves of its own
  const isOwn = (sub: GameCommand) => Object.keys(sub.words).length > 0;
  const forPlayers = ofGame
    .filter(({ rank }) => !STAFF.includes(rank))
    .flatMap((one) => [one, ...(one.is_optional ? one.subs.filter(isOwn) : [])]);
  const commands = COMMAND_GROUPS.flatMap((group) => group.commands);
  const wordsOf = (name: string) => commands.find((one) => one.name === name)?.words ?? [];
  const gameSubs = (name: string) => ofGame.find((one) => one.name === name)?.subs ?? [];
  const sorted = (words: readonly string[]) => words.toSorted();

  test('every one that players have, by its full name and with all its other names', () => {
    expect(ofGame.map(({ name }) => name)).toContain('fly');
    const byName = (one: { name: string }, other: { name: string }) => one.name.localeCompare(other.name);
    const shown = commands.map(({ name, also = [], needs, words }) => ({
      name,
      also: sorted(also),
      hasMore: needs !== undefined || words !== undefined,
    }));
    const all = forPlayers.map(({ name, also, is_alone }) => ({ name, also: sorted(also), hasMore: !is_alone }));
    expect(shown.toSorted(byName)).toEqual(all.toSorted(byName));
  });

  test('every one is in the group that it has in the game', () => {
    const groupsOf = (groups: readonly { id: string; commands: readonly { name: string }[] }[]) =>
      groups.map(({ id, commands }) => ({ id, names: sorted(commands.map(({ name }) => name)) }));
    const all = gameCommands
      .map(({ id, commands }) => ({
        id,
        commands: (commands as GameCommand[]).filter((one) => forPlayers.includes(one)),
      }))
      .filter(({ commands }) => commands.length > 0);
    const byId = (one: { id: string }, other: { id: string }) => one.id.localeCompare(other.id);
    const shown = COMMAND_GROUPS.map(({ id, commands }) => ({
      id,
      commands: commands.filter(({ name }) => ofGame.some((one) => one.name === name)),
    }));
    expect(groupsOf(shown).toSorted(byId)).toEqual(groupsOf(all).toSorted(byId));
  });

  test('every word that can come after one', () => {
    // Those of the game don't say every number, time and city there is
    const EXAMPLES: Record<string, string[]> = { time: ['18:30', 'Berlin'], seed: ['new', '123456'] };
    const words = Object.fromEntries(
      forPlayers
        .map((one): [string, string[]] => [
          one.name,
          [
            ...Object.keys(one.words),
            ...one.subs.filter((sub) => !forPlayers.includes(sub)).map(({ name }) => name),
            ...(EXAMPLES[one.name] ?? []),
          ],
        ])
        .filter(([, all]) => all.length > 0),
    );
    expect(Object.keys(words)).toEqual(expect.arrayContaining(['party', 'friend', 'emote', 'dance', 'weather']));
    expect(sorted(commands.filter((one) => one.words).map(({ name }) => name))).toEqual(sorted(Object.keys(words)));
    for (const [name, all] of Object.entries(words))
      expect({ name, words: sorted(wordsOf(name).map(({ word }) => word)) }).toEqual({ name, words: sorted(all) });

    for (const one of forPlayers) {
      const others = [
        ...Object.entries(one.words_also).map(([alias, meant]) => ({ alias, meant })),
        ...one.subs.flatMap((sub) => sub.also.map((alias) => ({ alias, meant: sub.name }))),
      ];
      const shown = wordsOf(one.name).flatMap(({ word, also = [] }) => also.map((alias) => `${alias}: ${word}`));
      expect(sorted(shown)).toEqual(sorted(others.map(({ alias, meant }) => `${alias}: ${meant}`)));
    }
    for (const { name, isOptional = false } of commands)
      expect({ name, isOptional }).toEqual({
        name,
        isOptional: forPlayers.find((one) => one.name === name)?.is_optional ?? false,
      });
  });

  test('whether a name comes after them', () => {
    for (const name of ['party', 'friend'])
      expect(wordsOf(name).map(({ word, needs }) => ({ word, takesName: needs !== undefined }))).toEqual(
        wordsOf(name).map(({ word }) => ({
          word,
          takesName: gameSubs(name).find((sub) => sub.name === word)?.takes_name ?? false,
        })),
      );
  });

  test('the times and numbers', () => {
    const times = Object.entries(ofGame.find(({ name }) => name === 'time')?.words ?? {});
    const hours = times.filter(([, about]) => /^\d+:\d+$/.test(about));
    expect(hours.length).toBeGreaterThan(0);
    for (const [word, hour] of hours) expect(wordsOf('time').find((one) => one.word === word)?.about).toContain(hour);
    for (const [rule, [least, most]] of Object.entries(RULE_LIMITS))
      expect(wordsOf('gamerules').find(({ word }) => word === rule)?.about).toContain(`from ${least} to ${most}`);
  });

  test('who can use them', () => {
    const leaders = gameSubs('party').filter(({ rank }) => rank === 'leader');
    expect(leaders.length).toBeGreaterThan(0);
    const shown = wordsOf('party').filter(({ rank }) => rank === 'leader');
    expect(sorted(shown.map(({ word }) => word))).toEqual(sorted(leaders.map(({ name }) => name)));

    // What changes the sky is for camp moderators as well, and the rest of a camp only for its owner
    for (const rank of ['team', 'owner']) {
      const of = (all: readonly { name: string; rank?: string }[]) =>
        sorted(all.filter((one) => one.rank === rank).map(({ name }) => name));
      expect(of(forPlayers).length).toBeGreaterThan(0);
      expect(of(commands)).toEqual(of(forPlayers));
    }
  });
});

test('the keyboard has every key of the game', () => {
  const FOR_STAFF = ['fly', 'hide'];
  const keys = [...constant(read('ui/keys.gd'), 'USUAL').matchAll(/&"(\w+)": KEY_(\w+)/g)];
  expect(keys.length).toBeGreaterThan(FOR_STAFF.length);

  const shown = CONTROLS.find((table) => table.id === 'keyboard')?.rows.flatMap((row) =>
    row.keys.map((key) => key.toUpperCase()),
  );
  for (const [, action = '', key] of keys) {
    if (FOR_STAFF.includes(action)) expect(shown).not.toContain(key);
    else expect(shown).toContain(key);
  }
});

test("the controller's table says what every button does in the game", () => {
  const SAID: Record<string, string> = {
    walk: 'Walk',
    look: 'Look around',
    run: 'Run',
    jump: 'Jump, or get up',
    accept: 'Crouch, go back, or say yes to a hug or to food',
    offer: "Use what's in front of you",
    interact: "Do something with who's next to you",
    emotes: 'Emotes and dances',
    light: 'Lantern or torch',
    talk: 'Talk to those nearby (hold)',
    party: 'Talk to your party (hold)',
    snowball: 'Make a snowball, and throw it',
    zoom: 'Zoom',
    players: "See who's here",
    show_page: 'Menu',
  };
  const script = read('ui/pad_input.gd');
  const inGame = [
    ...[...constant(script, 'ACTIONS').matchAll(/&"(\w+)": &"(\w+)"/g)].map(([, button = '', action = '']) => [
      action,
      button,
    ]),
    // What a button does by itself, such as jumping
    ...[...script.matchAll(/button == &"(\w+)": (?:Ui\.game|ui)\.(\w+)\(/g)].map(([, button = '', does = '']) => [
      does,
      button,
    ]),
  ];
  expect(inGame.length).toBe(Object.keys(SAID).length - ['walk', 'look', 'run', 'zoom'].length);
  expect(script).toContain('Pad.walk = right if is_swapped else left');
  expect(read('play/controls.gd')).toContain('Pad.held.get(&"r2", false)');

  const all = [...inGame, ['walk', 'left_stick'], ['look', 'right_stick'], ['run', 'r2'], ['zoom', 'up_down']];
  const shown = CONTROLS.find((table) => table.id === 'controller')?.rows.flatMap((row) =>
    'button' in row ? [[row.action, row.button]] : [],
  );
  expect(shown?.toSorted()).toEqual(all.map(([does = '', button = '']) => [SAID[does] ?? does, button]).toSorted());
});

test('the buttons on the website have the names of where they are', () => {
  const FACES = ['south', 'east', 'west', 'north'] as const;
  expect(FACES.map((which) => prompts.Xbox[which].name)).toEqual(['A', 'B', 'X', 'Y']);
  expect(FACES.map((which) => prompts.PlayStation[which].name)).toEqual(['Cross', 'Circle', 'Square', 'Triangle']);
});

test("the phone's table has every button of the game", () => {
  const hud = read('ui/hud/hud.gd');
  const [, microphone = ''] = /&"near": \{[^}]*\bon = &"([\w-]+)"/.exec(hud) ?? [];
  const names = [...hud.matchAll(/(?:HudButton\.of|button\.call)\(&"([\w-]+)"/g)].map(([, name = '']) => name);
  // message-circle is MessageCircle here, and some have another name by now
  const all = Object.entries(lucide);
  const inGame = [microphone, ...names].map((name) => {
    const [, icon] = all.find(([one]) => one.toLowerCase() === name.replaceAll('-', '')) ?? [];
    return Object.entries(icons).find(([, one]) => one === icon)?.[0] ?? name;
  });
  const shown = CONTROLS.find((table) => table.id === 'phone')?.rows.flatMap((row) =>
    'icon' in row ? [row.icon] : [],
  );
  expect(shown?.toSorted()).toEqual(inGame.toSorted() as typeof shown);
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

test('every article has a picture, and one with its title for links to it', () => {
  for (const { id } of news.NEWS)
    for (const ending of ['', '-plain']) expect(existsSync(join(PICTURES, `news/${id}${ending}.jpg`))).toBe(true);
});

test('what changed is only listed for updates, and nothing is empty', () => {
  for (const { kind, build, changes, parts } of news.NEWS) {
    if (kind === 'news') expect([build, changes]).toEqual([undefined, undefined]);
    for (const list of [parts, ...Object.values(changes ?? {})]) if (list) expect(list.length).toBeGreaterThan(0);
  }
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

// The list of keys has one of its own for phones
test('phones have neither Escape nor E, so wherever those are said, so is what to tap', () => {
  const said = TEXTS.filter((text) => text !== 'Escape' && /\bEscape\b|\bpress E\b/.test(text));
  expect(said.length).toBeGreaterThan(0);
  expect(said.filter((text) => !/on a phone|\btap\b/.test(text))).toEqual([]);
});
