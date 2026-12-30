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

/** The names in a constant, without those of anything inside them. */
function namesIn(script: string, name: string) {
  let inside = constant(script, name).replace(/"[^"]*"/g, '');
  while (/[{[(][^{}[\]()]*[}\])]/.test(inside)) inside = inside.replace(/[{[(][^{}[\]()]*[}\])]/g, '');
  return [...inside.matchAll(/(\w+) =/g)].map(([, one = '']) => one);
}

/** Other names in a constant, and what each of them stands for. */
const aliasesIn = (script: string, name: string) =>
  [...constant(script, name).matchAll(/(\w+) = "([\w-]+)"/g)].map(([, alias = '', meant = '']) => ({ alias, meant }));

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

describe('the chat commands are those of the game', () => {
  const script = read('net/chat/commands.gd');
  const partyWords = namesIn(script, 'PARTY_WORDS');
  const aliases = aliasesIn(script, 'ALIASES');
  const commands = COMMAND_GROUPS.flatMap((group) => group.commands);
  const wordsOf = (name: string) => commands.find((one) => one.name === name)?.words ?? [];
  const sorted = (words: readonly string[]) => words.toSorted();

  test('every one that players have, by its full name and with all its other names', () => {
    const staff = namesIn(script, 'STAFF');
    expect(staff).toContain('fly');
    const ofGame = [
      ...constant(script, 'COMMANDS').matchAll(/name = "([\w-]+)", short = "([\w-]*)",.*? needs = "([^"]*)"/g),
    ]
      .map(([, name = '', short, needs]) => ({
        name,
        also: sorted([
          ...(short ? [short] : []),
          ...aliases.filter(({ meant }) => meant === name).map((one) => one.alias),
        ]),
        hasMore: needs !== '',
      }))
      .filter(({ name }) => !staff.includes(name));
    // An emote as well, but with moves of its own
    ofGame.push({ name: 'dance', also: [], hasMore: true });

    const byName = (one: { name: string }, other: { name: string }) => one.name.localeCompare(other.name);
    const shown = commands.map(({ name, also = [], needs, words }) => ({
      name,
      also: sorted(also),
      hasMore: needs !== undefined || words !== undefined,
    }));
    expect(shown.toSorted(byName)).toEqual(ofGame.toSorted(byName));
  });

  test('every word that can come after one', () => {
    const season = [...namesIn(read('net/chat/season_words.gd'), 'WORDS'), 'stop', 'go'];
    const words = {
      party: partyWords,
      friend: namesIn(script, 'FRIEND_WORDS'),
      emote: namesIn(script, 'EMOTE_WORDS').filter((word) => word !== 'dance'),
      dance: namesIn(script, 'DANCE_WORDS'),
      cook: namesIn(script, 'FOOD_WORDS'),
      // The last two stand for any time and any city
      time: [...namesIn(script, 'times'), '18:30', 'Berlin'],
      weather: namesIn(script, 'SKIES'),
      season,
      gamerules: namesIn(script, 'RULES'),
      seed: ['new', '123456'],
    };
    expect(sorted(commands.filter((one) => one.words).map(({ name }) => name))).toEqual(sorted(Object.keys(words)));
    for (const [name, ofGame] of Object.entries(words))
      expect({ name, words: sorted(wordsOf(name).map(({ word }) => word)) }).toEqual({ name, words: sorted(ofGame) });

    for (const [name, aliases] of [
      ['party', aliasesIn(script, 'PARTY_ALIASES')],
      ['dance', aliasesIn(script, 'DANCE_ALIASES')],
    ] as const)
      for (const { word, also = [] } of wordsOf(name))
        expect(sorted(also)).toEqual(sorted(aliases.filter(({ meant }) => meant === word).map(({ alias }) => alias)));
  });

  test('whether a name comes after them', () => {
    const alone = [...constant(script, 'ALONE').matchAll(/"(\w+)"/g)].map(([, word]) => word);
    for (const { word, needs } of wordsOf('party'))
      expect({ word, isAlone: !needs }).toEqual({ word, isAlone: alone.includes(word) });
  });

  test('the times and numbers', () => {
    for (const [, word, hour = ''] of constant(script, 'times').matchAll(/(\w+) = \{.*about = "(\d+:\d+)"/g))
      expect(wordsOf('time').find((one) => one.word === word)?.about).toContain(hour);
    for (const [rule, [least, most]] of Object.entries(RULE_LIMITS))
      expect(wordsOf('gamerules').find(({ word }) => word === rule)?.about).toContain(`from ${least} to ${most}`);
  });

  test('who can use them', () => {
    const talk = read('ui/chat/chat_talk.gd');
    const party = /^static func set_party[\s\S]*?(?=^static func|^# ---)/m.exec(talk)?.[0] ?? '';
    const [, picked = ''] = /if action in \[([^\]]*)\] and party\.leader != party\.you/.exec(party) ?? [];
    const [, rest = ''] = /elif party\.leader != party\.you[\s\S]*?match action:([\s\S]*)/.exec(party) ?? [];
    const leaders = [...picked.matchAll(/"(\w+)"/g), ...rest.matchAll(/"(\w+)":/g)].map(([, word = '']) => word);
    expect(leaders.length).toBeGreaterThan(0);
    expect(
      sorted(
        wordsOf('party')
          .filter((one) => one.rank === 'leader')
          .map(({ word }) => word),
      ),
    ).toEqual(sorted(leaders));

    // What changes the sky is for camp moderators as well, and the rest of a camp only for its owner
    const changing = (check: string) =>
      [...talk.matchAll(new RegExp(`^static func _?set_(\\w+)(?:(?!^static func)[\\s\\S])*?${check}`, 'gm'))].map(
        ([, name]) => (name === 'rule' ? 'gamerules' : (name ?? '')),
      );
    const [, forOwners = ''] = /if command\.name == "([\w-]+)": return owns/.exec(script) ?? [];
    const of = (rank: string) => commands.filter((one) => one.rank === rank).map(({ name }) => name);
    expect(sorted(of('team'))).toEqual(sorted(changing('_ask_sky\\(')));
    expect(sorted(of('owner'))).toEqual(sorted([...changing('_may_change\\(\\)'), forOwners]));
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
