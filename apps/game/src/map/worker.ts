import { Land, type LandSeed } from '@campfire/shared';

import { drawMap } from './draw';

/** Draws maps apart from the page, which goes on meanwhile. */
self.addEventListener('message', ({ data }: MessageEvent<{ island: LandSeed; width: number }>) => {
  const context = new OffscreenCanvas(data.width, data.width).getContext('2d');
  if (!context) return;
  drawMap(context, new Land(data.island));
  const picture = context.canvas.transferToImageBitmap();
  self.postMessage({ island: data.island, picture }, { transfer: [picture] });
});
