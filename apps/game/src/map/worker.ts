import { Land, WIDEST } from '@campfire/shared';

import { drawMap } from './draw';
import type { Mapped } from './maps';

/** Draws maps apart from the page, which goes on meanwhile. */
self.addEventListener('message', ({ data }: MessageEvent<Mapped & { width: number }>) => {
  // Not on the graphics card, which leaves a faint edge around everything that is drawn onto the picture
  const context = new OffscreenCanvas(data.width, data.width).getContext('2d', { willReadFrequently: true });
  if (!context) return;
  const { island, compares, detailed } = data;
  const land = new Land(island);
  drawMap(context, land, compares ? WIDEST : land.half);
  const picture = context.canvas.transferToImageBitmap();
  self.postMessage({ island, compares, detailed, picture }, { transfer: [picture] });
});
