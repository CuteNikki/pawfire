import {
  CLOSE_BANNED,
  CLOSE_BLOCKED,
  CLOSE_ELSEWHERE,
  CLOSE_FULL,
  CLOSE_GONE,
  CLOSE_GUEST,
  CLOSE_KICKED,
  olderLook,
  readLooks,
  readMoves,
  type ClientEvent,
  type ServerEvent,
} from '@campfire/shared';

/** Waits between tries to reconnect, in ms. After the last one it gives up. */
const RETRIES = [500, 1000, 2000, 4000, 8000, 8000, 8000];
/** How long a server can take to let someone in, in ms. One that doesn't understand them never answers. */
const ANSWERS_WITHIN = 15_000;

/** Why the server doesn't want to go on. */
const REASONS = {
  [CLOSE_FULL]: 'full',
  [CLOSE_GONE]: 'gone',
  [CLOSE_BLOCKED]: 'blocked',
  [CLOSE_GUEST]: 'guest',
  [CLOSE_BANNED]: 'banned',
  [CLOSE_KICKED]: 'kicked',
  [CLOSE_ELSEWHERE]: 'elsewhere',
} as const;
export type Failure = (typeof REASONS)[keyof typeof REASONS] | 'unreachable';

export interface Handlers {
  /** The first message of every connection, which may not be the first one to this camp. */
  hello: (again: boolean) => ClientEvent;
  event: (event: ServerEvent) => void;
  /** The connection was lost, and is being tried again. */
  lost: () => void;
  /** It's over: they can't come in, were sent out, or the server can't be reached. */
  failed: (reason: Failure) => void;
}

/** What the game says goes one way, and what the server says the other. */
export interface Line {
  send(event: ClientEvent): void;
  /** Asks for an answer, for `delay` to say how long that takes in ms, once that's known. */
  ping(): void;
  readonly delay: number | null;
  close(): void;
}

/** The line to the game server, which picks itself up when it breaks. */
export class Connection implements Line {
  private socket: WebSocket | null = null;
  private tries = 0;
  private retry: ReturnType<typeof setTimeout> | undefined;
  private welcomed = false;
  /** Until the server has let the player in. */
  private patience: ReturnType<typeof setTimeout> | undefined;
  /** Whether the server is from before there was something that they can wear. */
  private isOlder = false;
  private pingedAt: number | null = null;
  private lastDelay: number | null = null;

  constructor(private handlers: Handlers) {
    this.open();
  }

  send(event: ClientEvent) {
    if (this.socket?.readyState !== WebSocket.OPEN) return;
    const said = event.type === 'look' && this.isOlder ? { ...event, look: olderLook(event.look) } : event;
    this.socket.send(JSON.stringify(said));
  }

  /**
   * Says who comes. An older server doesn't answer if they wear something that it doesn't know, so it hears about them
   * without that, too: servers go by the first one who joins on a connection, and by the last one in the menu.
   */
  private greet() {
    const hello = this.handlers.hello(this.welcomed);
    const both = [hello];
    if ('look' in hello) {
      const look = olderLook(hello.look);
      if (look !== hello.look) both.splice(hello.type === 'join' ? 1 : 0, 0, { ...hello, look });
    }
    for (const one of both) this.send(one);
    if (hello.type !== 'join') return;
    this.patience = setTimeout(() => {
      const { socket } = this;
      this.socket = null;
      socket?.close();
      this.closed();
    }, ANSWERS_WITHIN);
  }

  /** Asks the server for an answer, unless one is still on its way. */
  ping() {
    if (this.pingedAt !== null || this.socket?.readyState !== WebSocket.OPEN) return;
    this.pingedAt = performance.now();
    this.send({ type: 'ping' });
  }

  /** How long the last answer took, in ms, or how long the next one has been taking if that's more. */
  get delay() {
    if (this.lastDelay === null || this.pingedAt === null) return this.lastDelay;
    return Math.max(this.lastDelay, performance.now() - this.pingedAt);
  }

  close() {
    clearTimeout(this.retry);
    clearTimeout(this.patience);
    const { socket } = this;
    this.socket = null;
    socket?.close();
  }

  private open() {
    const { protocol, host } = window.location;
    const socket = new WebSocket(`${protocol === 'https:' ? 'wss' : 'ws'}://${host}/ws`);
    socket.binaryType = 'arraybuffer';
    this.socket = socket;
    this.pingedAt = this.lastDelay = null;

    socket.addEventListener('open', () => {
      if (socket === this.socket) this.greet();
    });
    socket.addEventListener('message', (message) => {
      if (socket !== this.socket) return;
      const { data } = message as MessageEvent<string | ArrayBuffer>;
      const event = typeof data === 'string' ? (JSON.parse(data, readLooks) as ServerEvent) : readMoves(data);
      if (event.type === 'pong') {
        if (this.pingedAt !== null) this.lastDelay = performance.now() - this.pingedAt;
        this.pingedAt = null;
        return;
      }
      if (event.type === 'welcome') {
        clearTimeout(this.patience);
        // One that knows glasses says of everyone whether they wear any
        this.isOlder = typeof data === 'string' && !data.includes('"glasses":');
        this.welcomed = true;
        this.tries = 0;
      }
      this.handlers.event(event);
    });
    socket.addEventListener('close', ({ code }) => {
      if (socket === this.socket) this.closed(code);
    });
  }

  private closed(code = -1) {
    clearTimeout(this.patience);
    const wait = RETRIES[this.tries];
    const reason = (REASONS as Partial<Record<number, Failure>>)[code] ?? 'unreachable';
    if (reason !== 'unreachable' || !this.welcomed || wait === undefined) {
      this.close();
      this.handlers.failed(reason);
      return;
    }
    if (this.tries === 0) this.handlers.lost();
    this.tries++;
    this.retry = setTimeout(() => this.open(), wait);
  }
}
