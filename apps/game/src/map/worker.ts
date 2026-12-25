import { Land, WIDEST } from '@campfire/shared';

import { drawMap } from './draw';
import type { Mapped } from './maps';

/** Draws maps apart from the page, which goes on meanwhile. */
self.addEventListener('message', ({ data }: MessageEvent<Mapped & { width: number }>) => {
  const context = new OffscreenCanvas(data.width, data.width).getContext('2d');
  if (!context) return;
  const { island, compares } = data;
  const land = new Land(island);
  drawMap(context, land, compares ? WIDEST : land.half);
  const picture = context.canvas.transferToImageBitmap();
  self.postMessage({ island, compares, picture }, { transfer: [picture] });
});
