import { Grids, Land, type LandSeed } from '@campfire/shared';

interface Order {
  seed: LandSeed;
  land: Promise<Land | null>;
  done: (land: Land | null) => void;
}

/**
 * Makes islands in a worker, one after the other. That takes a third of a second, in which nobody at any camp would get
 * anywhere. Only the last bit of it is left to do here, which nobody notices.
 */
export class IslandMaker {
  private worker: Worker | null = null;
  /** The one that is being made comes first. */
  private orders: Order[] = [];

  /** Null if it couldn't be made there. */
  make(seed: LandSeed) {
    const same = this.orders.find((order) => order.seed.size === seed.size && order.seed.seed === seed.seed);
    if (same) return same.land;
    const { promise: land, resolve: done } = Promise.withResolvers<Land | null>();
    this.orders.push({ seed, land, done });
    this.worker ??= this.start();
    this.worker.postMessage(seed);
    return land;
  }

  private start() {
    const worker = new Worker(new URL('./island-worker.ts', import.meta.url));
    worker.onmessage = ({ data }: MessageEvent<Grids['all']>) => {
      const order = this.orders.shift();
      order?.done(new Land(order.seed, new Grids(data)));
    };
    worker.onerror = ({ message }) => {
      console.error('Making islands:', message);
      worker.terminate();
      this.worker = null;
      for (const { done } of this.orders.splice(0)) done(null);
    };
    return worker;
  }
}
