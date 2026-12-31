import {
  CAMP_SIZES,
  HUB_SIZES,
  parseChanged,
  parseCode,
  parseDetails,
  type CampAbout,
  type CampDetail,
  type CampDetails,
} from './camps/camps';
import { parseRule, type RuleChange } from './camps/rules';
import { isGame, PROMOTIONS, type GameName, type Move } from './games';
import type { Point } from './land/props';
import type { FriendNews } from './people/friends';
import { isEmote, isTouch, parseLook, type Emote, type Look, type Touch } from './people/looks';
import type { Bars, Because, Measure, Role } from './people/moderation';
import type { Party, PartyInvite, PartyNews } from './people/parties';
import { isFood, type Food, type Snack } from './play/cooking';
import type { Catch } from './play/fish';
import type { Place, Throw } from './play/snowballs';
import type { Seat, TableState } from './play/tables';
import { isSeason, type CampSeason, type Season } from './sky/season';
import { isZone, type CampTime, type TimeChange } from './sky/time';
import { isWeather, type CampWeather, type WeatherChange } from './sky/weather';
import { cleanText } from './text';

export const MAX_NAME_LENGTH = 20;
export const MAX_CHAT_LENGTH = 160;
/** How many messages and rolls someone can send at once, and how long it takes to earn them back, in ms. */
export const CHATS = { most: 5, window: 5000 };
/** What can be left to chance, and how many sides it has. */
export const ROLLS = { dice: 6, coin: 2 } as const;
export type Roll = keyof typeof ROLLS;
/** How often positions are sent, both ways, per second. */
export const SEND_RATE = 15;
/** How many different dances there are. */
export const SEEDS = 2 ** 32;
/** The moves a dance is made of. A dance whose number is that of a move, from 0 on, has no others. */
export const DANCE_MOVES = ['sidestep', 'groove', 'kick', 'arms', 'disco', 'hips', 'twist'] as const;
export type DanceMove = (typeof DANCE_MOVES)[number];
/** How far someone can be for a pat or a hug, in metres, as those who touch walk up to them first. */
export const TOUCH_REACH = 1.6;
/** Close code for a camp that has no room left. */
export const CLOSE_FULL = 4001;
/** Close code when there's no camp with that code. */
export const CLOSE_GONE = 4002;
/** Close code for someone whom the camp's owner has blocked. */
export const CLOSE_BLOCKED = 4003;
/** Close code for a guest at a camp that is only for players with an account. */
export const CLOSE_GUEST = 4004;
/** Close code for someone who isn't allowed to play. They hear why right before. */
export const CLOSE_BANNED = 4005;
/** Close code for someone who was sent out, and may come back. */
export const CLOSE_KICKED = 4006;
/** Close code for someone who has to come back right away, as someone new to the others: with another pass for the voice chat. */
export const CLOSE_AGAIN = 4007;
/** Close code for someone whose account plays somewhere else now. */
export const CLOSE_ELSEWHERE = 4008;

/** How many random bytes the id is made of that a browser gives itself. */
export const BROWSER_BYTES = 16;
const BROWSER = new RegExp(`^[\\da-f]{${BROWSER_BYTES * 2}}$`);
export const parseBrowser = (value: unknown) => (typeof value === 'string' && BROWSER.test(value) ? value : null);
/** What tells the server who a guest is, for what isn't sent through the game's connection. */
export const BROWSER_HEADER = 'Pawfire-Browser';

/** Whether something that changes by itself stays what it is, or goes on. */
export type Pace = 'stop' | 'go';
const isPace = (value: unknown): value is Pace => value === 'stop' || value === 'go';

/** Where a player is, and what their legs are doing. */
export interface Pose {
  x: number;
  y: number;
  z: number;
  /** Direction they face, in radians around y. */
  yaw: number;
  /** Speed over the ground in m/s, for the walk. */
  speed: number;
  grounded: boolean;
  /** Whether they fly, which only those who look after the game can. */
  flies?: true;
  /** In which way they walk, run or fly this time, from 1 to GAITS, for that to look the same to everyone. */
  gait?: number;
  /** How far down they are: 1 in a crouch, 2 on all fours. */
  low?: Low;
  /** Whether they doze, as nothing has been done with them for long. Nobody does that in a crouch. */
  dozes?: true;
}

/** How many ways to walk there are at most, as many as fit into half a byte beside none. */
export const GAITS = 15;

export type Low = 1 | 2;

/**
 * One dance. Its number decides which moves follow each other, so everyone with the same one dances in sync.
 * A hug is one for two.
 */
export interface Dance {
  seed: number;
  /** When it began, on the server's clock in ms. */
  since: number;
}

export interface Player {
  id: string;
  /** A short one instead of the id, for what is sent all the time. It's someone else's once they have left. */
  number: number;
  name: string;
  /** Whether the camp is theirs. */
  isOwner: boolean;
  /** Whether its owner has picked them to help with it. Older servers don't know. */
  isCampModerator?: boolean;
  /** Whether they look after the whole game. */
  role: Role | null;
  look: Look;
  pose: Pose;
  /** An emote that goes on until they move, for those who join in the middle of it. */
  emote: Emote | null;
  /** Which dance it is, while they dance. */
  dance: Dance | null;
  /** Whether they wear a floatie. */
  floatie: boolean;
  /** Whether they hold their lantern or torch. */
  light: boolean;
  /** Where their bobber floats, while they fish. */
  fishing: Point | null;
  /** What hangs on their rod. */
  carries: Catch | null;
  /** What they have on a stick. */
  snack: Snack | null;
  /** Whether they have a snowball in their paw. */
  snowball: boolean;
  /** Whether they said that they are away for a while. Older servers don't know. */
  afk?: boolean;
}

export type ClientEvent =
  /**
   * `camp` is its code, or null for everyone's. `browser` is an id the browser made up for itself, to know a blocked
   * guest by. `at` is where the player was before losing the connection. `hidden` is for those who look after the game, to
   * come without anyone seeing them.
   */
  | {
      type: 'join';
      name: string;
      look: Look;
      camp: string | null;
      browser: string | null;
      at?: Pose | undefined;
      hidden?: boolean | undefined;
      /** The id they had until they lost the connection, for those who come back. */
      was?: string | undefined;
      /** Whether that's the program, which a link in the browser can lead to. */
      program?: boolean | undefined;
    }
  /**
   * They are in the menu that the game opens with, for their friends and their party to know. It's sent again when they
   * change who they are. Such a connection never gets to a camp.
   */
  | { type: 'menu'; name: string; look: Look; browser: string | null; program?: boolean | undefined }
  | { type: 'move'; pose: Pose }
  /** Null to stop, such as to stand up again. `seed` decides what it looks like, on every screen. For dances it's someone else's to dance along with them. `to` is whom they open their arms for. */
  | { type: 'emote'; emote: Exclude<Emote, Touch> | null; seed?: number | undefined; to?: string | undefined }
  /** `to` is someone else's id. A hug only happens if they have their arms open for this player. */
  | { type: 'touch'; touch: Touch; to: string; seed?: number | undefined }
  /** Changes how their cat looks. */
  | { type: 'look'; look: Look }
  | { type: 'floatie'; on: boolean }
  | { type: 'light'; on: boolean }
  /** They are away for a while, or back. The game says so once they move. */
  | { type: 'afk'; on: boolean }
  /** Changes what the camp is like: its name, who can come, and how many. */
  /** `changed` are those they changed, or null from games that don't say it. */
  | { type: 'details'; details: CampDetails; changed?: CampDetail[] | null }
  /** Changes what time it is for the whole camp. */
  | ({ type: 'time' } & TimeChange)
  /** Picks the weather or the season for the whole camp, which stays until someone lets it go on. */
  | { type: 'weather'; change: WeatherChange }
  | { type: 'season'; change: Season | Pace }
  /** Changes how the camp goes on by itself, and how fast. */
  | ({ type: 'rule' } & RuleChange)
  /** Casts a line. Walking off or doing something else ends it. */
  | { type: 'cast'; at: Point }
  /** Pulls the line in, hopefully with something on it. */
  | { type: 'reel' }
  /** Gives the sea back what hangs on the rod. */
  | { type: 'release'; at: Point }
  /** Holds something over the fire on a stick: `catch` is what hangs on their rod. */
  | { type: 'cook'; food: Food | 'catch' }
  /** Lights the campfire they stand at. */
  | { type: 'kindle' }
  /** Takes it off the fire. Walking off does that too. */
  | { type: 'take' }
  | { type: 'eat' }
  /** Offers it to someone who has their paws free, who can take it for `OFFER_TIME`. */
  | { type: 'offer'; to: string }
  /** Takes what someone offers. */
  | { type: 'accept'; from: string }
  /** Makes a snowball, throws the one they have, and says whom it hit. */
  | { type: 'snowball' }
  | ({ type: 'throw' } & Throw)
  | { type: 'splat'; to: string }
  /**
   * Sits down at a table to play, where a game begins as soon as there are two, and gets up again. Whoever is there first
   * picks the game, and the other one has to want the same.
   */
  | { type: 'sit-down'; table: number; seat: Seat; game: GameName }
  | { type: 'get-up' }
  /** To know how long an answer takes, which is a `pong`. */
  | { type: 'ping' }
  /** Says every now and then that their game goes on, which stands still in a browser's tab in the background. */
  | { type: 'awake' }
  /** `at` is how many moves there were before that one, to know which position it's for. */
  | { type: 'play'; move: Move; at: number }
  | { type: 'give-up' }
  /** Wants to play that next, while they wait for someone, or once it's over, where both have to want the same. */
  | { type: 'next-game'; game: GameName }
  /** Goes back to the fire in the middle, such as when they are stuck. */
  | { type: 'respawn' }
  /** `to` is for a whisper, which only that player gets. An `action` is what they do, such as "looks at the stars", for everyone. */
  | { type: 'chat'; text: string; to?: string | undefined; action?: true | undefined }
  /** Rolls a die or flips a coin. The server does it, so nobody can pick what comes up. */
  | { type: 'roll'; of: Roll }
  /** They began to write something like that, or stopped again. Sending it does that too. */
  | { type: 'typing'; on: boolean; to?: string | undefined }
  /** To everyone in their party, wherever they are. */
  | { type: 'party-chat'; text: string }
  /** To a friend, wherever they are: `to` is the friendship's id. */
  | { type: 'friend-chat'; to: string; text: string }
  /** Only for those who look after the game: be seen by nobody, and fly. */
  | { type: 'ghost'; hidden?: boolean | undefined; flying?: boolean | undefined }
  /** Also only for them: go to someone, wherever they are, or have someone at the same camp come. */
  | { type: 'go-to'; to: string }
  | { type: 'bring'; who: string }
  /** Go to whom a report is about without being seen, and hear them if it's about their voice. */
  | { type: 'look-into'; report: string }
  /** Only for developers: tell something to everyone who plays. */
  | { type: 'announce'; text: string };

/** What lets someone into a voice chat. */
export interface VoicePass {
  url: string;
  token: string;
  /** They can't talk, as they have no account or nobody sees them. */
  listensOnly: boolean;
  /** They look into a report, and nobody sees that they listen. */
  unseen: boolean;
}

export type ServerEvent =
  /** The answer to a `ping`. */
  | { type: 'pong' }
  /** `time` is the server's clock in ms, here and below. */
  | {
      type: 'welcome';
      time: number;
      you: string;
      players: Player[];
      about: CampAbout;
      /** Whether they can change the camp: its owner, or anyone on a server without accounts. */
      mayChange: boolean;
      campTime: CampTime;
      campWeather: CampWeather;
      campSeason: CampSeason;
      /** Which of the island's smaller fires burn. */
      lit: number[];
      /** What is going on at its tables. */
      tables: TableState[];
    }
  /** The owner changed something about the camp. If it's on another island now, a `table` follows for each of those there. */
  | { type: 'about'; about: CampAbout }
  /** `isBack` is for someone who lost the connection a moment ago and still looks the same, so that nobody has to read about it. */
  | { type: 'joined'; player: Player; isBack?: true }
  | { type: 'left'; id: string }
  /** How long it takes to each of them and back, in ms, for those where that's known. */
  | { type: 'pings'; pings: Record<string, number> }
  /**
   * Players who moved since the last one, by their numbers. Those who are far away aren't in every one of them. It
   * isn't sent as text, see `packMoves`.
   */
  | { type: 'moves'; time: number; moves: [number: number, pose: Pose][] }
  /** Dances also go to the dancer, who learns when theirs began, and hugs to both. `to` is who a touch or open arms are for. */
  | { type: 'emote'; id: string; emote: Emote | null; dance: Dance | null; to?: string; seed?: number }
  /** Someone else changes how their cat looks. */
  | { type: 'look'; id: string; look: Look }
  /** Someone else puts on a floatie, or takes it off. */
  | { type: 'floatie'; id: string; on: boolean }
  /** Someone else takes out their lantern or torch, or puts it away. */
  | { type: 'light'; id: string; on: boolean }
  /** Someone else is away for a while, or back. */
  | { type: 'afk'; id: string; on: boolean }
  /**
   * Someone changed what time it is. `set` if that was to another time, rather than only stopping it or going on.
   * Without an `id` the clock was only put right.
   */
  | { type: 'time'; id: string | null; campTime: CampTime; set: boolean }
  | { type: 'weather'; id: string; campWeather: CampWeather; campTime: CampTime; change: WeatherChange }
  /** Without an `id`, a new season began by itself. */
  | { type: 'season'; id: string | null; campSeason: CampSeason; change: Season | Pace }
  /** The camp became what it was before the server started again, or someone whom nobody sees changed it. */
  | { type: 'camp'; campTime: CampTime; campWeather: CampWeather; campSeason: CampSeason }
  /** Someone changed a rule, and this is what it's like at the camp with it. */
  | ({ type: 'rule'; id: string; campTime: CampTime; campWeather: CampWeather; campSeason: CampSeason } & RuleChange)
  /** Someone else casts a line, or null if a line is gone. One's own only comes back if it wasn't allowed. */
  | { type: 'fishing'; id: string; at: Point | null }
  /** Something pulls on someone's line, for `BITE_TIME`. */
  | { type: 'bite'; id: string }
  /** Someone pulled in their line, with nothing on it if it's null. */
  | { type: 'catch'; id: string; catch: Catch | null }
  /** Someone throws back what hung on their rod. */
  | { type: 'release'; id: string; at: Point }
  /** What someone has on a stick now, or null once it's gone, and how that came about. Everyone hears about their own. */
  /** `other` is who gets it from them, or who they get it from. */
  | {
      type: 'snack';
      id: string;
      snack: Snack | null;
      how: 'cook' | 'take' | 'eat' | 'give' | 'get';
      other?: string;
    }
  /** Someone lit one of the smaller fires, or it went out as nobody was there anymore. */
  | { type: 'fire'; fire: number; lit: boolean }
  /** Someone sat down at a table or got up, or a game began or ended. Or it says that a seat was taken already. */
  | { type: 'table'; table: number; state: TableState }
  /** Someone moved at a table, and until when the next one has to. */
  | { type: 'played'; table: number; move: Move; until: number }
  /** Someone makes a snowball, or doesn't have one anymore. One's own only comes back if they couldn't. */
  | { type: 'snowball'; id: string; on: boolean }
  /** Someone else throws theirs. It leaves their paw a moment later. */
  | ({ type: 'throw'; id: string } & Throw)
  /** It hit someone, `to`. */
  | { type: 'splat'; id: string; to: string }
  /** Someone offers what's on their stick, which only the two of them hear about. */
  | { type: 'offer'; id: string; to: string }
  /** With `to` it's a whisper, which goes to that player and back to the one who sent it. */
  | { type: 'chat'; id: string; name: string; text: string; to?: string; action?: true }
  /** Which side came up, from 1 on. The first one of a coin is heads. Everyone hears about their own as well. */
  | { type: 'roll'; id: string; name: string; of: Roll; side: number }
  /** Someone else writes something, or doesn't anymore. If it's a whisper, only the one who gets it hears that. */
  | { type: 'typing'; id: string; on: boolean }
  /** That player doesn't take whispers, or not from them. */
  | { type: 'whisper-closed'; to: string }
  /** That player isn't there, or nobody can see that they are. */
  | { type: 'whisper-gone'; to: string }
  /** A friend wrote, wherever they are, or they did themselves if it was `sent`. The `name` is always the friend's. */
  | { type: 'friend-chat'; friend: string; name: string; text: string; sent: boolean }
  /** A friend didn't get that, as they don't play anymore, or don't take whispers. */
  | { type: 'friend-missed'; friend: string; why: 'away' | 'closed' }
  /** Something about their friends has changed: who they are, or where. Without `news` there's nothing to say about it. */
  | { type: 'friends'; news: FriendNews | null }
  /**
   * What their party is like now, or null without one, and who else wants them. `news` is what has just happened. `run` is another one
   * once the server was started anew, which ends all parties.
   */
  | { type: 'party'; party: Party | null; invites: PartyInvite[]; news: PartyNews | null; run: string }
  /** Someone in their party wrote to it, who may be themselves. With an empty `id` it's the game, which has something to say in the menu. */
  | { type: 'party-chat'; id: string; name: string; text: string }
  /** What lets them hear their party and talk to it, on servers with voice chat. */
  | ({ type: 'party-voice'; party: string; member: string } & VoicePass)
  /** The leader of their party went to another camp, so they go there too. */
  | { type: 'follow'; name: string; look: Look; camp: { code: string | null; name: string } }
  /** They have opened the link of a camp in their browser, and want to go there with the program. */
  | { type: 'go'; camp: { code: string | null; name: string } }
  /** What lets them into the camp's voice chat, on servers that have one. */
  | ({ type: 'voice' } & VoicePass)
  /** The server didn't accept a move: go back here. Or someone who looks after the game, `by` name, put them there. */
  | { type: 'correct'; pose: Pose; by?: string; look?: Look }
  /** Someone looks after the game, or doesn't anymore. They hear themselves what it lets them do, and whether a developer has just decided it. */
  | { type: 'role'; id: string; role: Role | null; mayChange?: boolean; isNew?: boolean }
  /** For those who look after the game: someone does so as well from now on, or doesn't anymore, as a developer decided. */
  | { type: 'game-moderator'; on: boolean; name: string; look: Look | null; by: string }
  /**
   * Someone helps the owner with the camp, or doesn't anymore. They hear themselves what the camp is called, also when
   * they are somewhere else, without an `id` then.
   */
  | { type: 'camp-moderator'; id: string | null; on: boolean; camp?: string }
  /** Whether nobody sees them, and whether they can fly. */
  | { type: 'ghost'; hidden: boolean; flying: boolean }
  /** What they can't do for now. */
  | { type: 'bars'; bars: Bars }
  /** Something was done about them, `until` when, or it was `lifted`. */
  | ({ type: 'measure'; measure: Measure; until: number | null; lifted: boolean } & Because)
  /** For those who look after the game: how many reports there are to look at, and what the new one is. */
  | { type: 'reports'; open: number; news: { name: string; by: string; look: Look } | null }
  /** From the developers to everyone. Or it `failed`: what the player just did didn't work, and the text says why. */
  | { type: 'announcement'; text: string; failed?: true };

const isRecord = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null;

/**
 * No number in a message is further from 0 than this: not a place, in metres, nor how far someone has ever turned, in radians. Other
 * players' games get some of them as they are, and can't draw anyone who has turned by 1e300.
 */
const FURTHEST = 1e6;
/** Also not what's no number at all, or endless. */
const isNumber = (value: unknown): value is number => typeof value === 'number' && Math.abs(value) <= FURTHEST;

const isGait = (value: unknown) => Number.isInteger(value) && Number(value) >= 1 && Number(value) <= GAITS;

const isLow = (value: unknown): value is Low => value === 1 || value === 2;

function parsePose(value: unknown): Pose | null {
  if (!isRecord(value)) return null;
  const { x, y, z, yaw, speed, grounded, flies, gait, low, dozes } = value;
  if (![x, y, z, yaw, speed].every(isNumber) || typeof grounded !== 'boolean') return null;
  return {
    x,
    y,
    z,
    yaw,
    speed,
    grounded,
    ...(flies === true && { flies }),
    ...(isGait(gait) && { gait }),
    ...(isLow(low) && { low }),
    ...(dozes === true && !isLow(low) && { dozes }),
  } as Pose;
}

function parsePlace(value: unknown): Place | null {
  if (!isRecord(value)) return null;
  const { x, y, z } = value;
  return [x, y, z].every(isNumber) ? ({ x, y, z } as Place) : null;
}

const isCell = (value: unknown): value is number => isNumber(value) && Number.isInteger(value) && value >= 0;
/** Whether it's one of the possible ones is up to the game. */
function parseMove(value: unknown): Move | null {
  if (!isRecord(value) || !isCell(value.to) || (value.from !== null && !isCell(value.from))) return null;
  const into = PROMOTIONS.find((piece) => piece === value.into);
  return { from: value.from, to: value.to, ...(into && { into }) };
}

const isSeed = (value: unknown): value is number =>
  Number.isInteger(value) && (value as number) >= 0 && (value as number) < SEEDS;

const isRoll = (value: unknown): value is Roll => typeof value === 'string' && Object.hasOwn(ROLLS, value);

/**
 * The close code for a join that can't be read, as whoever wants to a camp waits for an answer, or null for any other message. All
 * games know these: with a new one, those from before it would come back again and again. Without a name, trying again asks for one.
 */
export function refuseJoin(message: string) {
  try {
    const event: unknown = JSON.parse(message);
    if (!isRecord(event) || event.type !== 'join' || readClientEvent(event)) return null;
    return (event.camp ?? null) !== null && !parseCode(event.camp) ? CLOSE_GONE : CLOSE_FULL;
  } catch {
    return null;
  }
}

/** Reads a client's message, or returns null if it isn't one. Never trust what a client sends. */
export function parseClientEvent(message: string): ClientEvent | null {
  try {
    return readClientEvent(JSON.parse(message));
  } catch {
    return null;
  }
}

/** The same for one that was already taken apart. */
export function readClientEvent(event: unknown): ClientEvent | null {
  if (!isRecord(event)) return null;

  switch (event.type) {
    case 'join': {
      const look = parseLook(event.look);
      if (typeof event.name !== 'string' || !look) return null;
      const name = cleanText(event.name, MAX_NAME_LENGTH);
      const camp = parseCode(event.camp);
      // Never to another camp than the one they meant
      if (!name || ((event.camp ?? null) !== null && !camp)) return null;
      const browser = parseBrowser(event.browser);
      const hidden = event.hidden === true || undefined;
      const at = parsePose(event.at) ?? undefined;
      const was = typeof event.was === 'string' ? event.was : undefined;
      return { type: 'join', name, look, camp, browser, at, hidden, was, program: event.program === true || undefined };
    }
    case 'menu': {
      const look = parseLook(event.look);
      const name = typeof event.name === 'string' ? cleanText(event.name, MAX_NAME_LENGTH) : '';
      const program = event.program === true || undefined;
      return name && look ? { type: 'menu', name, look, browser: parseBrowser(event.browser), program } : null;
    }
    case 'move': {
      const pose = parsePose(event.pose);
      return pose && { type: 'move', pose };
    }
    case 'emote': {
      const { emote, seed, to } = event;
      if (emote !== null && (!isEmote(emote) || isTouch(emote))) return null;
      if ((seed !== undefined && !isSeed(seed)) || (to !== undefined && typeof to !== 'string')) return null;
      return { type: 'emote', emote, seed, to };
    }
    case 'touch': {
      const { touch, to, seed } = event;
      if (!isTouch(touch) || typeof to !== 'string' || (seed !== undefined && !isSeed(seed))) return null;
      return { type: 'touch', touch, to, seed };
    }
    case 'look': {
      const look = parseLook(event.look);
      return look && { type: 'look', look };
    }
    case 'floatie':
    case 'light':
    case 'afk':
      return typeof event.on === 'boolean' ? { type: event.type, on: event.on } : null;
    case 'details': {
      // Which of the sizes a camp can have, only the camp knows
      const details = parseDetails(event.details, [...CAMP_SIZES, ...HUB_SIZES]);
      return details && { type: 'details', details, changed: parseChanged(event.details) };
    }
    case 'time': {
      const { hour, moves, zone } = event;
      if (zone !== undefined) return isZone(zone) ? { type: 'time', zone } : null;
      if (hour !== undefined && !isNumber(hour)) return null;
      if (moves !== undefined && typeof moves !== 'boolean') return null;
      if (hour === undefined && moves === undefined) return null;
      return { type: 'time', hour, moves };
    }
    case 'weather': {
      const { change } = event;
      return change === 'aurora' || isPace(change) || isWeather(change) ? { type: 'weather', change } : null;
    }
    case 'season': {
      const { change } = event;
      return isPace(change) || isSeason(change) ? { type: 'season', change } : null;
    }
    case 'rule': {
      const change = parseRule(event.rule, event.value);
      return change && { type: 'rule', ...change };
    }
    case 'cast':
    case 'release': {
      const { at } = event;
      if (!isRecord(at) || !isNumber(at.x) || !isNumber(at.z)) return null;
      return { type: event.type, at: { x: at.x, z: at.z } };
    }
    case 'reel':
    case 'respawn':
    case 'kindle':
    case 'take':
    case 'eat':
    case 'snowball':
    case 'get-up':
    case 'ping':
    case 'awake':
    case 'give-up':
      return { type: event.type };
    case 'sit-down': {
      const { table, seat, game } = event;
      const isSeat = isCell(table) && (seat === 0 || seat === 1);
      return isSeat && isGame(game) ? { type: 'sit-down', table, seat, game } : null;
    }
    case 'next-game':
      return isGame(event.game) ? { type: 'next-game', game: event.game } : null;
    case 'play': {
      const move = parseMove(event.move);
      return move && isCell(event.at) ? { type: 'play', move, at: event.at } : null;
    }
    case 'throw': {
      const [from, velocity] = [parsePlace(event.from), parsePlace(event.velocity)];
      return from && velocity && { type: 'throw', from, velocity };
    }
    case 'cook': {
      const { food } = event;
      return food === 'catch' || isFood(food) ? { type: 'cook', food } : null;
    }
    case 'offer':
    case 'splat':
      return typeof event.to === 'string' ? { type: event.type, to: event.to } : null;
    case 'accept':
      return typeof event.from === 'string' ? { type: 'accept', from: event.from } : null;
    case 'chat': {
      const text = typeof event.text === 'string' ? cleanText(event.text, MAX_CHAT_LENGTH) : '';
      const { to } = event;
      // A whisper with something wrong with it must never become a message to everyone
      if (!text || (to !== undefined && typeof to !== 'string')) return null;
      if (event.action !== undefined && (event.action !== true || to !== undefined)) return null;
      return { type: 'chat', text, to, action: event.action };
    }
    case 'roll':
      return isRoll(event.of) ? { type: 'roll', of: event.of } : null;
    case 'typing': {
      const { on, to } = event;
      if (typeof on !== 'boolean' || (to !== undefined && typeof to !== 'string')) return null;
      return { type: 'typing', on, to };
    }
    case 'party-chat': {
      const text = typeof event.text === 'string' ? cleanText(event.text, MAX_CHAT_LENGTH) : '';
      return text ? { type: 'party-chat', text } : null;
    }
    case 'friend-chat': {
      const text = typeof event.text === 'string' ? cleanText(event.text, MAX_CHAT_LENGTH) : '';
      return text && typeof event.to === 'string' ? { type: 'friend-chat', to: event.to, text } : null;
    }
    case 'ghost': {
      const { hidden, flying } = event;
      const isSwitch = (value: unknown) => value === undefined || typeof value === 'boolean';
      return isSwitch(hidden) && isSwitch(flying)
        ? { type: 'ghost', hidden: hidden as boolean | undefined, flying: flying as boolean | undefined }
        : null;
    }
    case 'go-to':
      return typeof event.to === 'string' ? { type: 'go-to', to: event.to } : null;
    case 'look-into':
      return typeof event.report === 'string' ? { type: 'look-into', report: event.report } : null;
    case 'bring':
      return typeof event.who === 'string' ? { type: 'bring', who: event.who } : null;
    case 'announce': {
      const text = typeof event.text === 'string' ? cleanText(event.text, MAX_CHAT_LENGTH) : '';
      return text ? { type: 'announce', text } : null;
    }
    default:
      return null;
  }
}
