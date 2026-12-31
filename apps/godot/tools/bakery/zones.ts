// bun tools/bakery/zones.ts: writes game/shared/zones.gd, as Godot knows nothing about time zones. Every zone there is, how far
// ahead of UTC it is from when on, and the places that the chat finds times by.
import { readFileSync } from 'node:fs';

const ROOT = new URL('../..', import.meta.url).pathname;
const PAWFIRE = `${import.meta.dir}/../../../..`;
const { placeOf } = await import(`${PAWFIRE}/packages/shared/src/sky/time.ts`);
/** As long as it takes for all days of the week to come around again. */
const [FROM, UNTIL] = [Date.UTC(2024, 0, 1), Date.UTC(2052, 0, 1)];
const WEEK = 7 * 24 * 60 * 60_000;
const MINUTE = 60_000;

const known = Intl.supportedValuesOf('timeZone');
const zi = readFileSync('/usr/share/zoneinfo/tzdata.zi', 'utf8');
/** Other names, such as Asia/Calcutta. Those without a place aren't what anyone is in. */
const links = [...zi.matchAll(/^L (\S+) (\S+)$/gm)].map(([, , name]) => name!);
const works = (zone: string) => {
  try {
    return Boolean(new Intl.DateTimeFormat('en', { timeZone: zone }));
  } catch {
    return false;
  }
};
const zones = [...new Set([...known, ...links, 'UTC'])].filter(works).toSorted();

/** In minutes. */
function reader(zone: string) {
  const format = new Intl.DateTimeFormat('en', {
    timeZone: zone,
    hourCycle: 'h23',
    year: 'numeric',
    month: 'numeric',
    day: 'numeric',
    hour: 'numeric',
    minute: 'numeric',
    second: 'numeric',
  });
  return (at: number) => {
    const parts = Object.fromEntries(format.formatToParts(at).map(({ type, value }) => [type, Number(value)]));
    return Math.round(
      (Date.UTC(parts.year!, parts.month! - 1, parts.day, parts.hour, parts.minute, parts.second) - at) / MINUTE,
    );
  };
}

const lists: string[] = [];
const byZone = new Map<string, number>();
for (const zone of zones) {
  const offset = reader(zone);
  /** From when on, in minutes since 1970, and how far ahead. */
  const changes = [0, offset(FROM)];
  for (let at = FROM; at < UNTIL; at += WEEK) {
    let [before, after] = [at, at + WEEK];
    if (offset(before) === offset(after)) continue;
    const next = offset(after);
    while (after - before > MINUTE) {
      const middle = Math.floor((before + after) / 2 / MINUTE) * MINUTE;
      if (offset(middle) === next) after = middle;
      else before = middle;
    }
    changes.push(after / MINUTE, next);
  }
  const text = `[${changes.join(', ')}]`;
  if (!lists.includes(text)) lists.push(text);
  byZone.set(zone, lists.indexOf(text));
}

/** Big cities that no time zone is named after, with the one they're in. */
const OTHER_PLACES: Record<string, string> = {
  Barcelona: 'Europe/Madrid',
  Beijing: 'Asia/Shanghai',
  Boston: 'America/New_York',
  Cologne: 'Europe/Berlin',
  Delhi: 'Asia/Kolkata',
  Edinburgh: 'Europe/London',
  Frankfurt: 'Europe/Berlin',
  Hamburg: 'Europe/Berlin',
  Kyoto: 'Asia/Tokyo',
  Kyiv: 'Europe/Kiev',
  'Las Vegas': 'America/Los_Angeles',
  Manchester: 'Europe/London',
  Miami: 'America/New_York',
  Milan: 'Europe/Rome',
  Montreal: 'America/Toronto',
  Mumbai: 'Asia/Kolkata',
  Munich: 'Europe/Berlin',
  Osaka: 'Asia/Tokyo',
  'Rio de Janeiro': 'America/Sao_Paulo',
  'San Francisco': 'America/Los_Angeles',
  Seattle: 'America/Los_Angeles',
  Washington: 'America/New_York',
};
const places = Object.entries<string>({
  ...Object.fromEntries(known.map((zone) => [placeOf(zone), zone])),
  ...OTHER_PLACES,
}).sort(([a], [b]) => a.localeCompare(b));

const quoted = (text: string) => JSON.stringify(text);
await Bun.write(
  `${ROOT}/game/shared/zones.gd`,
  `class_name Zones
# Made by tools/bakery/zones.ts, never by hand: all time zones until 2052, as Godot only knows the one of the device

# From when on, in minutes since 1970, and how many minutes ahead of UTC then, one after the other
const OFFSETS: Array = [
${lists.map((list) => `\t${list},`).join('\n')}
]
# Which of those each zone has
const ZONES := {
${[...byZone].map(([zone, list]) => `\t${quoted(zone)}: ${list},`).join('\n')}
}
# Every place whose time can be picked, with its zone, from A to Z
const PLACES: Array = [
${places.map(([place, zone]) => `\t[${quoted(place)}, ${quoted(zone)}],`).join('\n')}
]

static func has(zone: String) -> bool: return ZONES.has(zone)

# How many minutes ahead of UTC a zone is at a moment, in ms since 1970
static func offset_at(zone: String, moment: float) -> int:
	if not ZONES.has(zone): return 0
	var changes: Array = OFFSETS[ZONES[zone]]
	var minute := moment / 60000
	for i in range(changes.size() - 2, 0, -2):
		if minute >= changes[i]: return changes[i + 1]
	return changes[1]
`,
);
console.log(`${zones.length} zones in ${lists.length} kinds, ${places.length} places`);
