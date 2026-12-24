import type { Emote } from '@campfire/shared';

import { Game } from './game/game';
import { Connection } from './net/connection';
import { applyEvent, useStore } from './store';

const ERRORS = {
  full: 'The camp is full right now. Try again in a bit.',
  unreachable: "Can't reach the camp. Check your connection and try again.",
};

/** Ties the world, the connection and the interface together. */
export class Session {
  private connection: Connection | null = null;
  private game: Game;
  private unsubscribe: () => void;

  constructor(container: HTMLElement) {
    this.game = new Game(container, useStore.getState().fur, (event) => this.connection?.send(event));
    this.unsubscribe = useStore.subscribe(({ fur }) => this.game.setFur(fur));
    if (import.meta.env.DEV) Object.assign(window, { game: this.game });
  }

  join() {
    this.connection?.close();
    useStore.setState({ phase: 'joining', error: null, chat: [] });
    this.connection = new Connection({
      hello: () => {
        const { name, fur, phase } = useStore.getState();
        return { type: 'join', name, fur, at: phase === 'reconnecting' ? this.game.pose() : undefined };
      },
      event: (event) => {
        this.game.handle(event);
        applyEvent(event);
      },
      lost: () => useStore.setState({ phase: 'reconnecting' }),
      failed: (reason) => this.leave(ERRORS[reason]),
    });
  }

  leave(error: string | null = null) {
    this.connection?.close();
    this.connection = null;
    this.game.stop();
    useStore.setState({ phase: 'menu', error, players: {} });
  }

  say(text: string) {
    this.connection?.send({ type: 'chat', text });
  }

  emote(emote: Emote) {
    this.game.emote(emote);
  }

  dispose() {
    this.unsubscribe();
    this.connection?.close();
    this.game.dispose();
    useStore.setState({ phase: 'menu', players: {} });
  }
}
