/** The benchmark is a page of its own, for each run to begin with nothing loaded and nobody around. */
const ADDRESS = '#benchmark';

/** Tests have no address. */
export const isBenchmark = () => globalThis.location?.hash === ADDRESS;

/** Loads the page anew, as going back to the game does. See main.tsx. */
export function openBenchmark() {
  location.hash = ADDRESS;
}
export function leaveBenchmark() {
  history.replaceState(null, '', `${location.pathname}${location.search}`);
  location.reload();
}
