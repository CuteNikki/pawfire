import { Grids, Land, type LandSeed } from '@campfire/shared';

interface Order {
  seed: LandSeed;
  land: Promise<Land | null>;
  done: (land: Land | null) => void;
}

/** How long one may take, in ms, which is many times as long as it does on a busy server. After that, the worker hangs. */
const PATIENCE = 10_000;

const openWorker = () => new Worker(new URL('./island-worker.ts', import.meta.url));

/**
 * Makes islands in a worker, one after the other. That takes a third of a second, in which nobody at any camp would get
 * anywhere. Only the last bit of it is left to do here, which nobody notices.
 */
export class IslandMaker {
  private worker: Worker | null = null;
  /** The one that is being made comes first. */
  private orders: Order[] = [];
  /** Ends the wait for that one. */
  private limit: Timer | undefined;

  constructor(
    private open: () => Worker = openWorker,
    private patience = PATIENCE,
  ) {}

  /** Always answers, with null if it couldn't be made there. */
  make(seed: LandSeed) {
    const same = this.orders.find((order) => order.seed.size === seed.size && order.seed.seed === seed.seed);
    if (same) return same.land;
    const { promise: land, resolve: done } = Promise.withResolvers<Land | null>();
    this.orders.push({ seed, land, done });
    this.worker ??= this.start();
    this.worker.postMessage(seed);
    if (this.orders.length === 1) this.wait();
    return land;
  }

  private start() {
    const worker = this.open();
    /** What a worker does that has already been given up means nothing. */
    const giveUp = (why: unknown) => {
      if (worker === this.worker) this.giveUp(why);
    };
    worker.onmessage = ({ data }: MessageEvent<Grids['all']>) => {
      const [order] = this.orders;
      if (worker !== this.worker || !order) return;
      try {
        if (!Array.isArray(data) || !data.length || !data.every((grid) => ArrayBuffer.isView(grid)))
          throw new Error('That is no island');
        const { length } = data;
        const land = new Land(order.seed, new Grids(data));
        if (data.length !== length) throw new Error('Something was missing');
        this.orders.shift();
        this.wait();
        order.done(land);
      } catch (error) {
        giveUp(error);
      }
    };
    worker.onerror = ({ message }) => giveUp(message);
    worker.onmessageerror = () => giveUp('The answer got lost');
    worker.addEventListener('close', () => giveUp('The worker has ended'));
    return worker;
  }

  /** For the one that is being made from now on, if there is any. */
  private wait() {
    clearTimeout(this.limit);
    if (this.orders.length) this.limit = setTimeout(() => this.giveUp('It takes too long'), this.patience);
  }

  /** Nobody waits for this worker any longer. The next island gets a new one. */
  private giveUp(why: unknown) {
    console.error('Making islands:', why);
    const { worker } = this;
    this.worker = null;
    worker?.terminate();
    const orders = this.orders.splice(0);
    this.wait();
    for (const { done } of orders) done(null);
  }
}
