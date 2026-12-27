/** Stands in for Pawfire's own sounds, which its voices come out of. */
const context = new AudioContext();
const main = new GainNode(context);
main.connect(context.destination);
export const sounds = { context, main };

// Browsers keep a page quiet until someone touches it
const wake = () => context.state === 'running' || void context.resume();
for (const kind of ['touchend', 'pointerup', 'keydown']) window.addEventListener(kind, wake, { capture: true });
