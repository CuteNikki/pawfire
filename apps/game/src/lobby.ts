import { cleanText, MAX_NAME_LENGTH, type ClientEvent, type ServerEvent } from '@campfire/shared';

import { hear, readFriends } from './friends';
import { describeMeasure } from './moderation';
import { Connection } from './net/connection';
import { hearFromParty } from './party';
import { playEvent } from './sound/messages';
import { readBrowser } from './storage';
import { addLine, applyEvent, useStore } from './store';

/** How long a new name or look has to stay before the others see it, in ms, as finding one takes a few clicks. */
export const SETTLED = 500;
/** Until it's tried again when the server can't be reached, in ms. */
const RETRY = 5000;

type Follow = Extract<ServerEvent, { type: 'follow' }>;

const nameOf = ({ name } = useStore.getState()) => cleanText(name, MAX_NAME_LENGTH);

/**
 * The line to the server from the menu that the game opens with, for the player's friends and party. Camps have one of their
 * own. Those who haven't said who they are yet have none.
 */
export class Lobby {
  private connection: Connection | null = null;
  private timer: ReturnType<typeof setTimeout> | undefined;
  private unsubscribe: () => void;

  constructor(private onFollow: (event: Follow) => void) {
    this.unsubscribe = useStore.subscribe((state, before) => {
      if (state.account !== before.account) this.close();
      const isSame = state.account === before.account && state.phase === before.phase;
      if (!isSame) this.update();
      else if (state.name !== before.name || state.look !== before.look) this.updateIn(SETTLED);
    });
    this.update();
  }

  private updateIn(wait: number) {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => this.update(), wait);
  }

  /** Has the server know who is in the menu, for as long as someone is. */
  private update() {
    clearTimeout(this.timer);
    const { account, phase } = useStore.getState();
    // Until they are at a camp, for the party not to lose sight of them in between
    const isHere = account !== null && (phase === 'menu' || phase === 'joining');
    if (!isHere) this.close();
    else if (nameOf()) {
      if (this.connection) this.connection.send(this.hello());
      else this.connection = this.connect();
    }
  }

  private hello() {
    return { type: 'menu', name: nameOf(), look: useStore.getState().look, browser: readBrowser() } as const;
  }

  private connect() {
    const connection: Connection = new Connection({
      hello: () => this.hello(),
      event: (event) => {
        if (connection === this.connection) this.hear(event);
      },
      lost: () => {},
      failed: (reason) => {
        if (connection !== this.connection) return;
        this.connection = null;
        useStore.setState({ party: null, partyInvites: [] });
        if (reason === 'unreachable') this.updateIn(RETRY);
      },
    });
    return connection;
  }

  /** To a friend or the party, which is all that there is to write to from here. */
  send(event: Extract<ClientEvent, { type: 'friend-chat' | 'party-chat' }>) {
    this.connection?.send(event);
  }

  private hear(event: ServerEvent) {
    switch (event.type) {
      case 'follow':
        if (useStore.getState().phase === 'menu') this.onFollow(event);
        break;
      case 'party-chat':
      case 'friend-chat':
      case 'friend-missed':
      case 'bars':
        playEvent(event);
        applyEvent(event);
        break;
      case 'measure':
        // Whoever can't play hears that once they try
        if (event.measure !== 'game') addLine(null, describeMeasure(event), event.lifted ? 'news' : 'error');
        break;
      case 'friends':
        playEvent(event);
        hear(event.news);
        break;
      case 'party':
        playEvent(event);
        applyEvent(event);
        // It says who of them is in it
        void readFriends();
        if (event.news) hearFromParty(event.news);
    }
  }

  private close() {
    clearTimeout(this.timer);
    this.connection?.close();
    this.connection = null;
  }

  dispose() {
    this.unsubscribe();
    this.close();
  }
}
