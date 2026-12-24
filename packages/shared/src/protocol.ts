import { isEmote, parseLook, type Emote, type Look } from './looks';

export const MAX_PLAYERS = 12;
export const MAX_NAME_LENGTH = 20;
export const MAX_CHAT_LENGTH = 160;
/** How often positions are sent, both ways, per second. */
export const SEND_RATE = 15;
/** Close code for a camp that has no room left. */
export const CLOSE_FULL = 4001;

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
}

export interface Player {
  id: string;
  name: string;
  look: Look;
  pose: Pose;
  /** An emote that goes on until they move, for those who join in the middle of it. */
  emote: Emote | null;
}

export type ClientEvent =
  /** `at` is where the player was before losing the connection. */
  | { type: 'join'; name: string; look: Look; at?: Pose | undefined }
  | { type: 'move'; pose: Pose }
  /** Null to stop, such as to stand up again. */
  | { type: 'emote'; emote: Emote | null }
  | { type: 'chat'; text: string };

export type ServerEvent =
  | { type: 'welcome'; you: string; players: Player[] }
  | { type: 'joined'; player: Player }
  | { type: 'left'; id: string }
  /** Everyone who moved since the last one. `time` is the server's clock in ms. */
  | { type: 'moves'; time: number; moves: [id: string, pose: Pose][] }
  | { type: 'emote'; id: string; emote: Emote | null }
  | { type: 'chat'; id: string; name: string; text: string }
  /** The server didn't accept a move: go back here. */
  | { type: 'correct'; pose: Pose };

// Control characters, and the marks that turn text around or can't be seen
const INVISIBLE = /[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/gu;

/** One line of plain text, cut to `length` characters. An emoji's joiner is kept, so families stay together. */
export function cleanText(text: string, length: number) {
  const plain = text
    .replace(INVISIBLE, (mark) => (mark === '\u200d' ? mark : ' '))
    .replace(/\s+/g, ' ')
    .trim();
  return [...plain].slice(0, length).join('').trim();
}

const isRecord = (value: unknown): value is Record<string, unknown> => typeof value === 'object' && value !== null;

function parsePose(value: unknown): Pose | null {
  if (!isRecord(value)) return null;
  const { x, y, z, yaw, speed, grounded } = value;
  const numbers = [x, y, z, yaw, speed];
  if (!numbers.every((number) => Number.isFinite(number)) || typeof grounded !== 'boolean') return null;
  return { x, y, z, yaw, speed, grounded } as Pose;
}

/** Reads a client's message, or returns null if it isn't one. Never trust what a client sends. */
export function parseClientEvent(message: string): ClientEvent | null {
  let event: unknown;
  try {
    event = JSON.parse(message);
  } catch {
    return null;
  }
  if (!isRecord(event)) return null;

  switch (event.type) {
    case 'join': {
      const look = parseLook(event.look);
      if (typeof event.name !== 'string' || !look) return null;
      const name = cleanText(event.name, MAX_NAME_LENGTH);
      if (!name) return null;
      return { type: 'join', name, look, at: parsePose(event.at) ?? undefined };
    }
    case 'move': {
      const pose = parsePose(event.pose);
      return pose && { type: 'move', pose };
    }
    case 'emote':
      return event.emote === null || isEmote(event.emote) ? { type: 'emote', emote: event.emote } : null;
    case 'chat': {
      const text = typeof event.text === 'string' ? cleanText(event.text, MAX_CHAT_LENGTH) : '';
      return text ? { type: 'chat', text } : null;
    }
    default:
      return null;
  }
}
