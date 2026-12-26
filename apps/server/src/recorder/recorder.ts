import { fileURLToPath } from 'node:url';

import type { Asked, Recorded, Speaker } from './messages';

/** When to start it anew after it has ended, in ms. */
const AGAIN = 5000;

/**
 * Remembers the last minute of what's said in the voice chat, for reports about it. That happens in a program of its own,
 * so that nothing in there can end the game.
 */
export class Recorder {
  private listener: Bun.Subprocess | null = null;

  constructor(
    private env: Record<string, string | undefined>,
    private onRecorded: (recorded: Recorded) => void,
  ) {
    this.start();
  }

  private start() {
    const { LIVEKIT_URL, LIVEKIT_INSIDE_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET } = this.env;
    this.listener = Bun.spawn([process.execPath, fileURLToPath(new URL('./listener.ts', import.meta.url))], {
      // The server may reach the voice server at another address than browsers do
      env: { LIVEKIT_URL: LIVEKIT_INSIDE_URL || LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET },
      serialization: 'advanced',
      ipc: (recorded: Recorded) => this.onRecorded(recorded),
      // What LiveKit says about itself
      stdout: 'ignore',
      stderr: 'inherit',
      onExit: (_, code, signal) => {
        this.listener = null;
        console.error(`Recording the voice chat ended with ${signal ?? code}, and starts again`);
        setTimeout(() => this.start(), AGAIN).unref();
      },
    });
  }

  /** Someone was reported for what they say, where they may be in more than one voice chat. */
  keep(report: string, whom: Speaker[]) {
    const asked: Asked = { report, whom };
    this.listener?.send(asked);
  }
}
