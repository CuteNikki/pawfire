// What is typed into the chat, and what Pawfire makes of it, for tests/commands.gd
import { PAWFIRE, picker, write } from './write';

const { readCommand, suggest, suggestReaders, isQuestion, aboutWord, commandsFor, usageOf, RULES, NOBODY } = await import(`${PAWFIRE}/apps/game/src/commands.ts`);
const { splitMentions, withName } = await import(`${PAWFIRE}/apps/game/src/mentions.ts`);
const { SEASON_WORDS } = await import(`${PAWFIRE}/apps/game/src/season-words.ts`);
const { describeCampEvent, describeEdit, describeStaffEvent } = await import(`${PAWFIRE}/apps/game/src/history-words.ts`);
const { random, pick } = picker(9);

const one = (id: string, name: string, friend?: string) => ({ id, name, ...(friend && { friend }) });
const others = [one('1', 'Mo'), one('2', 'Mochi'), one('3', 'Mochi the Cat'), one('4', 'Ämil'), one('5', 'a')];
const [ana, bo, cy, dee] = [one('f1', 'Ana', 'f1'), one('f2', 'Bo', 'f2'), one('i1', 'Cy'), one('m1', 'Dee Dee')];
const circles = [
  NOBODY,
  { ...NOBODY, friends: [ana, bo], asking: [cy], blocked: [dee], elsewhere: [bo], invites: [cy], party: [dee], staff: 'moderator', owns: true },
  { ...NOBODY, friends: [ana], elsewhere: [ana], role: 'leader', party: [dee, others[0]], isPublic: true, staff: 'developer' },
  { ...NOBODY, friends: [ana], elsewhere: [ana], role: 'leader', party: [dee], inMenu: true },
  { ...NOBODY, invites: [cy, bo], role: 'member', party: [ana] },
];
const names = [...others, ana, bo, cy, dee].map(({ name }) => name);
const commands = commandsFor({ staff: 'developer', inMenu: false, owns: true }).flatMap(({ name, short }: any) => [name, ...(short ? [short] : [])]);
const words = [
  '', 'add', 'accept', 'decline', 'remove', 'list', 'create', 'invite', 'join', 'leave', 'public', 'private', 'warp', 'promote', 'kick', 'disband', 'night', 'here', 'stop', 'go', 's', 'su',
  '18', '18:30', '24', '9:05', '12:60', '1:2', 'berlin', 'new york', 'new', 'münchen', 'munich', 'los', 'san ', "st john's", 'rain', 'aurora', 'christmas', 'new', '4711', '99999999999', '-1', '4294967295', '4294967296',
  'dayMinutes', 'dayMinutes 40', 'dayminutes 1', 'dayMinutes 1441', 'dayMinutes 2.5', 'dayMinutes on', 'timeCycle off', 'timecycle ', 'seasonDays calendar', 'seasonDays c', 'seasonDays 101', 'auroras always', 'auroras on', 'auroras ', 'gravity 2', 'hello there',
];
const lines = new Set(['', '/', '//', '/ w Mochi hi', 'hello', '1/2', '  /nope', 'hi @moc', 'hi @mochi the', '@Mochi', 'me@mo', 'hi @mo how are you', '@', 'a @a', '\n/time', '/w @mochi the cat  hi @Mo']);
for (const command of commands) {
  lines.add(`/${command}`);
  lines.add(`/${command.slice(0, 2)}`);
  for (const word of words) lines.add(`/${command} ${word}`);
  for (let i = 0; i < 25; i++) {
    const name = pick(names);
    const begun = random() < 0.4 ? name.slice(0, Math.ceil(random() * name.length)) : name;
    lines.add(`/${random() < 0.2 ? command.toUpperCase() : command} ${random() < 0.5 ? pick(words) + ' ' : ''}${random() < 0.6 ? '@' : ''}${random() < 0.3 ? begun.toLowerCase() : begun}${random() < 0.3 ? '  hey you' : ''}`);
  }
}
const isSeedNew = (line: string) => /^\s*\/seed\s+new\s*$/i.test(line);
/** Where Godot has no null, it's empty. */
const asked = (found: any) => {
  if (!found) return {};
  const it = { ...found };
  if (it.name === 'time' || it.name === 'rule') it.change ??= {};
  if (it.name === 'weather' || it.name === 'season') it.change ??= '';
  if (it.name === 'rule') it.rule ??= '';
  return it;
};
const suggested = (found: any[]) => found.map((it) => (it.kind === 'command' ? { kind: 'command', command: it.command.name } : 'word' in it ? { ...it, about: aboutWord(it) } : it));
const told = [];
for (const line of lines) for (const [at, circle] of circles.entries())
  told.push({ line, circle: at, read: isSeedNew(line) ? null : asked(readCommand(line, others, circle)), ways: suggested(suggest(line, others, circle)), readers: suggestReaders(line, circle), question: isQuestion(line) });
const texts = ['hi @mochi the cat, and @Mo!', '@Mochis @nobody me@Mo', '', '@mo@mo @mo', '@@Mo', 'x @a. y @ämil', '@Mochi @Mochi the Cat'].map((text) => [text, splitMentions(text, others)]);
const about = [['You asked {name} to be friends', 'a'], ['{name} joined', '{name}'], ['Back online', 'Mochi'], ['{name}{name}', 'b']].map(([text, name]) => [text, name, withName(text, name)]);
// Every part of a camp with a few values, and everything that can be done, for the histories
const values = [null, true, false, 7, 2.5, 'Cozy corner', [], ['chill', 'fishing'], 'large', 'storm', 'valentines', 'America/New_York', 'always', '18:30'];
const parts = ['name', 'isPublic', 'accountsOnly', 'voice', 'size', 'tags', 'island', 'seed', 'hour', 'zone', 'weather', 'season', 'timeCycle', 'dayMinutes', 'weatherCycle', 'weatherMinutes', 'seasonCycle', 'seasonDays', 'auroras', 'gravity'];
const edits = parts.flatMap((what) => values.map((before, at) => ({ what, before, after: values[(at + 1) % values.length] })));
const people = [null, { name: 'Mo', look: null, isGuest: false }, { name: 'Mo', look: null, isGuest: true }];
const campEvents = ['edit', 'send-out', 'keep-out', 'let-in', 'pick-camp-moderator', 'drop-camp-moderator', 'dance'].flatMap((action) => people.map((whom) => ({ action, whom })));
const staffEvents = ['measure', 'lift', 'report', 'unseen', 'look-into', 'pick-game-moderator', 'drop-game-moderator', 'announce', 'edit', 'dance'].flatMap((action) =>
  people.flatMap((whom) => [null, 'warn', 'chat', 'game'].flatMap((measure) => [null, 1798391045000].flatMap((until) => [[null, ''], ['spam', ''], ['other', 'Again']].map(([reason, note]) => ({ action, whom, measure, until, reason, note, camp: 'Cozy corner' }))))));
// Browsers have a narrow space in the time
const plain = (said: string[]) => said.map((text) => text.replaceAll('\u202f', ' '));
await write('commands', {
  history: {
    edits: edits.map((edit) => { const { what, before, after } = describeEdit(edit); return [edit, [what, before, after]]; }),
    camp: campEvents.map((event) => [event, describeCampEvent(event)]),
    staff: staffEvents.map((event) => [event, plain(describeStaffEvent(event))]),
  },
  others, circles: circles.map((circle) => ({ ...circle, role: circle.role ?? '', staff: circle.staff ?? '' })), told, texts, about, seasonWords: SEASON_WORDS,
  usage: commandsFor({ staff: 'developer', inMenu: false, owns: true }).map((command: any) => [command.name, command.short ?? '', usageOf(command), command.about]),
  rules: Object.fromEntries(Object.entries(RULES).map(([rule, { about, values }]: any) => [rule, { about, values: Object.entries(values) }])),
});
