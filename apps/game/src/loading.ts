/** The paw from index.html, which fills with light even while the browser is busy. */
const screen = document.getElementById('loading');
/** Background tabs draw no pictures, so waiting for one takes this long at most, in ms. */
const PATIENCE = 200;

/** Until the browser has drawn what's on the page now. */
const drawn = () =>
  new Promise<void>((resolve) => {
    setTimeout(resolve, PATIENCE);
    requestAnimationFrame(() => requestAnimationFrame(() => resolve()));
  });

screen?.addEventListener('transitionend', () => {
  screen.hidden = screen.classList.contains('done');
});

/** Takes away the paw, once the first picture of the world is behind it. */
export async function endLoading() {
  await drawn();
  screen?.classList.add('done');
}

/** Shows the paw while something keeps the browser busy. */
export async function whileLoading(work: () => void) {
  if (screen) {
    screen.hidden = false;
    screen.classList.remove('done');
  }
  await drawn();
  work();
  await endLoading();
}
