import { expect, test } from 'bun:test';

import { isQuestion, NOBODY, readCommand, suggest, suggestReaders, type Circle, type Someone } from './commands';
import { splitMentions, withName } from './mentions';

const [mo, mochi, long] = [
  { id: '1', name: 'Mo' },
  { id: '2', name: 'Mochi' },
  { id: '3', name: 'Mochi the Cat' },
];
const people = [mo, mochi, long];
const read = (line: string) => readCommand(line, people);
const names = (typed: string) =>
  suggest(typed, people).map((found) => {
    if (found.kind === 'command') return `/${found.command.name}`;
    if (found.kind === 'zone') return found.place;
    if (found.kind === 'rule') return found.rule;
    if (found.kind === 'value') return found.value;
    if ('word' in found) return found.word;
    return 'someone' in found ? found.someone.name : found.kind;
  });

test('finds who a whisper is for, also with spaces in the name and with or without an @', () => {
  expect(read('/w Mochi hello there')).toEqual({ name: 'whisper', to: mochi, text: 'hello there' });
  expect(read('/whisper @mo hi')).toEqual({ name: 'whisper', to: mo, text: 'hi' });
  expect(read('/W @Mochi the cat  hi')).toEqual({ name: 'whisper', to: long, text: 'hi' });
  expect(read('/w Mochi')).toEqual({ name: 'whisper', to: mochi, text: '' });
});

test('never takes a command that went wrong for a message', () => {
  for (const line of [
    '/w Clover secret',
    '/w',
    '/w @',
    '/wisper Mochi secret',
    '/',
    '/ w Mochi hi',
    '/123',
    '  /nope',
  ]) {
    expect(read(line)).toEqual({ error: expect.any(String) });
  }
  for (const line of ['hello', 'what is /w for?', '', '1/2']) expect(read(line)).toBeNull();
});

test('asks for the seed of the island, or for another one', () => {
  expect(read('/seed')).toEqual({ name: 'seed', seed: null });
  expect(read('/seed 4711')).toEqual({ name: 'seed', seed: 4711 });
  expect(read('/seed new')).toEqual({ name: 'seed', seed: expect.any(Number) });
  for (const line of ['/seed -1', '/seed 99999999999', '/seed old'])
    expect(read(line)).toEqual({ error: expect.any(String) });
});

test('suggests commands, and then names', () => {
  expect(names('/')).toEqual([
    '/whisper',
    '/friend',
    '/party',
    '/partychat',
    '/mute',
    '/unmute',
    '/block',
    '/unblock',
    '/report',
    '/time',
    '/weather',
    '/season',
    '/gamerules',
    '/seed',
    '/respawn',
    '/help',
  ]);
  expect(names('/w')).toEqual(['/whisper', '/weather']);
  expect(names('/gamerule')).toEqual(['/gamerules']);
  expect(read('/gamerule dayMinutes 40')).toEqual(read('/gamerules dayMinutes 40'));
  expect(names('/gamerule s')).toEqual(['seasonCycle', 'seasonDays']);
  expect(names('/he')).toEqual(['/help']);
  expect(names('/w ')).toEqual(['Mo', 'Mochi', 'Mochi the Cat']);
  expect(names('/whisper @moc')).toEqual(['Mochi', 'Mochi the Cat']);
  expect(names('/w mochi the')).toEqual(['Mochi the Cat']);
  expect(names('/w Mochi hello')).toEqual([]);
});

test('finds friends, and those who are none', () => {
  const [ana, bo, cy] = [
    { id: 'a', name: 'Ana' },
    { id: 'b', name: 'Bo' },
    { id: 'c', name: 'Cy' },
  ];
  const circle = { ...NOBODY, friends: [ana], asking: [bo], blocked: [cy] };
  const friend = (line: string) => readCommand(line, people, circle);
  expect(friend('/friend')).toEqual({ name: 'friend', action: 'list' });
  expect(friend('/friends list')).toEqual({ name: 'friend', action: 'list' });
  expect(friend('/friend add @mochi the cat')).toEqual({ name: 'friend', action: 'add', to: long });
  expect(friend('/friend remove ana')).toEqual({ name: 'friend', action: 'remove', to: ana });
  expect(friend('/friend Accept bo')).toEqual({ name: 'friend', action: 'accept', to: bo });
  expect(friend('/block @Mo')).toEqual({ name: 'block', to: mo });
  expect(friend('/mute @Mo')).toEqual({ name: 'mute', to: mo });
  expect(friend('/unmute mo')).toEqual({ name: 'unmute', to: mo });
  expect(friend('/unblock cy')).toEqual({ name: 'unblock', to: cy });
  for (const line of ['/friend mochi', '/friend add', '/friend remove Bo', '/friend add Ana', '/block', '/unblock Mo'])
    expect(friend(line)).toEqual({ error: expect.any(String) });

  const found = (typed: string) =>
    suggest(typed, people, circle).map((one) => ('someone' in one ? one.someone.name : 'word' in one && one.word));
  expect(found('/friend a')).toEqual(['add', 'accept']);
  expect(found('/friend remove @')).toEqual(['Ana']);
  expect(found('/friend decline ')).toEqual(['Bo']);
  expect(found('/block @moc')).toEqual(['Mochi', 'Mochi the Cat']);
  expect(found('/unblock ')).toEqual(['Cy']);
  expect(found('/mute @moc')).toEqual(['Mochi', 'Mochi the Cat']);
  expect(isQuestion('/friend')).toBe(true);
});

test('reads times as words and as on a clock', () => {
  const change = (line: string) => {
    const asked = read(line);
    return asked && 'change' in asked ? asked.change : asked;
  };
  expect(change('/time')).toBeNull();
  expect(change('/time Night')).toEqual({ hour: 23 });
  expect(change('/weather aurora')).toBe('aurora');
  expect(change('/time stop')).toEqual({ moves: false });
  expect(change('/time 18:30')).toEqual({ hour: 18.5 });
  expect(change('/time 7')).toEqual({ hour: 7 });
  for (const line of ['/time 24', '/time 12:60', '/time noonish', '/time aurora', '/time 1:2']) {
    expect(read(line)).toEqual({ error: expect.any(String) });
  }
  expect(names('/time ')).toContain('sunset');
  expect(names('/time night please')).toEqual([]);
});

test('finds the time of a place', () => {
  expect(read('/time new york')).toEqual({ name: 'time', change: { zone: 'America/New_York' } });
  expect(read('/time Munich')).toEqual({ name: 'time', change: { zone: 'Europe/Berlin' } });
  expect(read('/time here')).toEqual({ name: 'time', change: { zone: expect.any(String) } });
  expect(read('/time atlantis')).toEqual({ error: expect.any(String) });
  expect(names('/time new y')).toEqual(['New York']);
  expect(names('/time s').slice(0, 3)).toEqual(['sunrise', 'sunset', 'stop']);
  expect(names('/time berl')).toEqual(['Berlin']);
});

test('reads the weather and the season', () => {
  expect(read('/weather')).toEqual({ name: 'weather', change: null });
  expect(read('/weather Snow')).toEqual({ name: 'weather', change: 'snow' });
  expect(read('/weather stop')).toEqual({ name: 'weather', change: 'stop' });
  expect(read('/season Fall')).toEqual({ name: 'season', change: 'fall' });
  expect(read('/season rain')).toEqual({ error: expect.any(String) });
  expect(names('/season s')).toEqual(['spring', 'summer', 'stop']);
  expect(read('/weather hail')).toEqual({ error: expect.any(String) });
  expect(names('/weather s')).toEqual(['storm', 'snow', 'stop']);
});

test('reads rules', () => {
  const rule = (line: string) => {
    const asked = read(line);
    return asked && 'change' in asked && asked.change;
  };
  expect(read('/gamerules')).toEqual({ name: 'rule', rule: null, change: null });
  expect(read('/gamerules daymInutes')).toEqual({ name: 'rule', rule: 'dayMinutes', change: null });
  expect(rule('/gamerules dayMinutes 40')).toEqual({ rule: 'dayMinutes', value: 40 });
  expect(rule('/gamerules timecycle off')).toEqual({ rule: 'timeCycle', value: false });
  expect(rule('/gamerules seasonDays calendar')).toEqual({ rule: 'seasonDays', value: null });
  expect(rule('/gamerules auroras always')).toEqual({ rule: 'auroras', value: 'always' });
  for (const line of [
    '/gamerules auroras on',
    '/gamerules gravity 2',
    '/gamerules dayMinutes 0',
    '/gamerules dayMinutes calendar',
    '/gamerules timeCycle 5',
  ])
    expect(read(line)).toEqual({ error: expect.any(String) });
  expect(names('/gamerules s')).toEqual(['seasonCycle', 'seasonDays']);
  expect(names('/gamerules timeCycle ')).toEqual(['on', 'off']);
  expect(names('/gamerules dayMinutes 1')).toEqual(['10', '1440']);
  expect(names('/gamerules day 1')).toEqual([]);
});

test('knows a whole question from a line that is still being typed', () => {
  for (const line of ['/time', '/weather ', '/gamerules', '/gamerules dayMinutes', '/gamerules daymInutes '])
    expect(isQuestion(line)).toBe(true);
  for (const line of ['/time n', '/gamerules day', '/gamerules dayMinutes 4', '/w ', 'time'])
    expect(isQuestion(line)).toBe(false);
});

test('suggests names after an @, but not in the middle of a word', () => {
  expect(names('hi @moc')).toEqual(['Mochi', 'Mochi the Cat']);
  expect(names('hi @mochi the')).toEqual(['Mochi the Cat']);
  expect(suggest('@Mochi', [long, mochi]).map((found) => 'someone' in found && found.someone)).toEqual([mochi, long]);
  expect(names('me@mo')).toEqual([]);
  expect(names('hi @mo how are you')).toEqual([]);
  expect(suggest('hi @Mo', [mo])).toEqual([{ kind: 'mention', someone: mo, from: 3, whole: true }]);
});

test('finds the names in a message', () => {
  const mentions = (text: string) =>
    splitMentions(text, people).map((part) => (part.mention ? `[${part.text}]` : part.text));
  expect(mentions('hi @mochi the cat, and @Mo!')).toEqual(['hi ', '[@Mochi the Cat]', ', and ', '[@Mo]', '!']);
  expect(mentions('@Mochis @nobody me@Mo')).toEqual(['@Mochis @nobody me@Mo']);
  expect(splitMentions('', people)).toEqual([]);
});

test('whispers get to those who are here, and to friends elsewhere', () => {
  const [ana, bo] = [
    { id: 'f1', name: 'Ana', friend: 'f1' },
    { id: 'p2', name: 'Bo' },
  ] as [Someone, Someone];
  const circle: Circle = { ...NOBODY, elsewhere: [ana] };
  expect(readCommand('/w @Ana hello', [bo], circle)).toEqual({ name: 'whisper', to: ana, text: 'hello' });
  expect(readCommand('/w Bo hi', [bo], circle)).toEqual({ name: 'whisper', to: bo, text: 'hi' });
  expect(suggest('/w ', [bo], circle).map((one) => 'someone' in one && one.someone)).toEqual([bo, ana]);
  // They can't do anything else with someone who isn't here
  expect(readCommand('/mute @Ana', [bo], circle)).toEqual({ error: expect.any(String) });
});

test('parties have their own words, as in other games', () => {
  const [ana, bo, cy] = ['Ana', 'Bo', 'Cy'].map((name) => ({ id: name, name })) as [Someone, Someone, Someone];
  const circle: Circle = { ...NOBODY, friends: [ana], elsewhere: [ana], invites: [bo], party: [cy] };
  const party = (line: string, one: Circle = circle) => readCommand(line, [cy], one);
  expect(party('/party')).toEqual({ name: 'party', action: 'list' });
  expect(party('/p warp')).toEqual({ name: 'party', action: 'warp' });
  expect(party('/p invite @Ana')).toEqual({ name: 'party', action: 'invite', to: ana });
  // Friends or not, as long as they are here
  expect(party('/party invite cy')).toEqual({ name: 'party', action: 'invite', to: cy });
  expect(party('/party promote cy')).toEqual({ name: 'party', action: 'promote', to: cy });
  expect(party('/party accept')).toEqual({ name: 'party', action: 'join', to: bo });
  expect(party('/party join Cy')).toEqual({ name: 'party', action: 'join', to: cy });
  expect(party('/party create')).toEqual({ name: 'party', action: 'create' });
  for (const line of ['/party dance', '/party invite', '/party invite Bo', '/party kick Ana'])
    expect(party(line)).toEqual({ error: expect.any(String) });
  expect(party('/party accept', NOBODY)).toEqual({ error: expect.any(String) });
  expect(party('/pc hello @Ana')).toEqual({ name: 'partychat', text: 'hello @Ana' });
  expect(party('/pc')).toEqual({ name: 'partychat', text: '' });

  const found = (typed: string) =>
    suggest(typed, [], circle).map((one) =>
      'word' in one ? one.word : 'someone' in one ? one.someone.name : one.kind,
    );
  const role = (one: Partial<Circle>) =>
    suggest('/party ', [], { ...circle, invites: [], ...one }).map((one) => 'word' in one && one.word);
  expect(role({})).toEqual(['create', 'invite', 'join', 'list']);
  expect(role({ invites: [bo] })).toEqual(['join', 'decline', 'create', 'invite', 'list']);
  expect(role({ role: 'member' })).toEqual(['invite', 'leave', 'list']);
  expect(role({ role: 'leader', isPublic: true })).toContain('private');
  expect(found('/party join ')).toEqual(['Bo', 'Ana']);
  expect(suggest('/p k', [], { ...circle, role: 'leader' })).toEqual([{ kind: 'party', word: 'kick' }]);
  expect(found('/p kick ')).toEqual(['Cy']);
  expect(found('/party invite @a')).toEqual(['Ana']);
});

test('only those who look after the game find out about their commands', () => {
  const asMod = (line: string) => readCommand(line, people, { ...NOBODY, staff: 'moderator' });
  expect(read('/fly')).toEqual({ error: expect.stringContaining('There is no /fly') });
  expect(names('/fl')).toEqual([]);
  expect(asMod('/fly')).toEqual({ name: 'fly' });
  expect(asMod('/tp @Mochi')).toEqual({ name: 'goto', to: mochi });
  expect(asMod('/moderate Clover')).toEqual({ error: expect.any(String) });
  // Which could be about a camp moderator just as well
  expect(asMod('/mod Mochi')).toEqual({ error: expect.stringContaining('There is no /mod') });
  expect(asMod('/announce hi')).toEqual({ error: expect.any(String) });
  expect(readCommand('/announce hi there', people, { ...NOBODY, staff: 'developer' })).toEqual({
    name: 'announce',
    text: 'hi there',
  });
  expect(read('/report @Mo')).toEqual({ name: 'report', to: mo });
});

test('only owners pick camp moderators', () => {
  const owner = { ...NOBODY, owns: true };
  expect(readCommand('/camp-moderator @Mochi', people, owner)).toEqual({ name: 'camp-moderator', to: mochi });
  expect(suggest('/camp-m', people, owner).map((one) => one.kind === 'command' && one.command.name)).toEqual([
    'camp-moderator',
  ]);
  expect(suggest('/camp-moderator @Mochi', people, owner)[0]).toMatchObject({ kind: 'person', someone: mochi });
  // Looking after the whole game has nothing to do with it
  for (const circle of [NOBODY, { ...NOBODY, staff: 'developer' as const }, { ...owner, inMenu: true }]) {
    expect(readCommand('/camp-moderator @Mochi', people, circle)).toEqual({ error: expect.any(String) });
    expect(suggest('/camp-m', people, circle)).toEqual([]);
  }
});

test('what the game says about someone has their name in it, whatever that is', () => {
  const show = (text: string, name: string) =>
    withName(text, name).map((part) => (part.mention ? `[${part.text}]` : part.text));
  expect(show('You asked {name} to be friends', 'a')).toEqual(['You asked ', '[a]', ' to be friends']);
  expect(show('{name} joined', '{name}')).toEqual(['[{name}]', ' joined']);
  expect(show('Back online', 'Mochi')).toEqual(['Back online']);
});

test('the menu only has what works without a camp', () => {
  const inMenu: Circle = {
    ...NOBODY,
    inMenu: true,
    role: 'leader',
    staff: 'developer',
    friends: [mochi, long],
    elsewhere: [mochi, long],
    party: [mo],
  };
  const words = (typed: string) =>
    suggest(typed, [], inMenu).map((found) =>
      found.kind === 'command' ? found.command.name : 'word' in found ? found.word : found.kind,
    );
  expect(words('/')).toEqual(['whisper', 'friend', 'party', 'partychat', 'unblock', 'help']);
  expect(words('/party ')).not.toContain('warp');
  expect(words('/friend ')).not.toContain('add');
  for (const line of ['/time night', '/respawn', '/fly', '/party warp', '/friend add Mochi'])
    expect(readCommand(line, [], inMenu)).toEqual({ error: 'That only works at a camp' });
  expect(readCommand('/nope', [], inMenu)).toEqual({ error: expect.stringContaining('There is no /nope') });
  expect(readCommand('/w Mochi hi', [], inMenu)).toEqual({ name: 'whisper', to: mochi, text: 'hi' });

  const readers = (typed: string) =>
    suggestReaders(typed, inMenu).map((found) => ('someone' in found ? found.someone.name : found.kind));
  expect(readers('')).toEqual(['to-party', 'Mochi', 'Mochi the Cat']);
  expect(readers('@mochi t')).toEqual(['Mochi the Cat']);
  expect(readers('par')).toEqual(['to-party']);
  expect(readers('hello')).toEqual([]);
});
