/** Settles when the browser gets to its next picture, and tells when that was. */
export const nextFrame = () => new Promise<number>((done) => requestAnimationFrame(done));
