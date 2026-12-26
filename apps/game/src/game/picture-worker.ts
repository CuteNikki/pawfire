/** What was drawn, and the size of the picture it becomes. */
export interface Drawn {
  bitmap: ImageBitmap;
  width: number;
  height: number;
}

/** Makes data URLs of what the graphics card has drawn, apart from the game, which goes on meanwhile. */
self.onmessage = async ({ data: { bitmap, width, height } }: MessageEvent<Drawn>) => {
  const canvas = new OffscreenCanvas(width, height);
  const context = canvas.getContext('2d', { willReadFrequently: true });
  context?.drawImage(bitmap, 0, 0, width, height);
  bitmap.close();
  const reader = new FileReader();
  reader.onload = () => self.postMessage(reader.result);
  reader.readAsDataURL(await canvas.convertToBlob());
};
