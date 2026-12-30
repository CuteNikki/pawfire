import { Grids, Land, type LandSeed } from '@campfire/shared';

declare const self: Worker;

/** Makes islands beside everything else that the server does. */
self.onmessage = ({ data }: MessageEvent<LandSeed>) => {
  const grids = new Grids();
  new Land(data, grids);
  self.postMessage(
    grids.all,
    grids.all.map(({ buffer }) => buffer as ArrayBuffer),
  );
};
