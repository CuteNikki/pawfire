const ANIMALS = {
  cat: 'Cat',
  dog: 'Dog',
  fox: 'Fox',
  bunny: 'Bunny',
  bear: 'Bear',
  redPanda: 'Red panda',
  raccoon: 'Raccoon',
  monkey: 'Monkey',
  mouse: 'Mouse',
  otter: 'Otter',
  deer: 'Deer',
  sheep: 'Sheep',
  axolotl: 'Axolotl',
};
const OUTFITS = 4;
const SETTLE = 'cubic-bezier(0.22, 1, 0.36, 1)';
const calm = matchMedia('(prefers-reduced-motion: reduce)');
const find = (query) => document.querySelector(query);

/** Calls back whenever an element comes onto the screen or leaves it. */
function watch(element, change, margin = '0px') {
  new IntersectionObserver(([entry]) => change(entry.isIntersecting), { rootMargin: margin }).observe(element);
}

// Parts of the page arrive once they're scrolled to
for (const element of document.querySelectorAll('.arrives'))
  watch(element, (seen) => seen && element.classList.add('there'), '0px 0px -12% 0px');

// Films only play while they're seen, and never for those who want less motion
const tall = matchMedia('(max-aspect-ratio: 4 / 5)');
const seen = new Set();
function play(film) {
  if (!seen.has(film) || calm.matches || film.closest('.place:not(.on)')) return film.pause();
  const file = (tall.matches && film.dataset.tall) || film.dataset.wide;
  if (film.getAttribute('src') !== file) film.src = file;
  // It isn't allowed to while saving battery: then its picture stays
  film.play().catch(() => {});
}
const films = [...document.querySelectorAll('video')];
for (const film of films) {
  film.addEventListener('playing', () => film.classList.add('shown'));
  watch(film, (now) => {
    if (now) seen.add(film);
    else seen.delete(film);
    play(film);
  });
}
for (const change of [calm, tall]) change.addEventListener('change', () => films.forEach(play));

// The bar at the top: part of the sky first, then on its own. Its button comes once the big one is gone
const header = find('header');
const headerButton = header.querySelector('.button');
new ResizeObserver(() => {
  const room = headerButton.offsetWidth + parseFloat(getComputedStyle(header).columnGap);
  header.style.setProperty('--button', `${room}px`);
}).observe(headerButton);
watch(find('#start'), (atTop) => header.classList.toggle('floating', !atTop));
watch(find('.hero .buttons'), (there) => {
  header.classList.toggle('with-button', !there);
  headerButton.inert = there;
});

// Who you are
const friend = find('#friend');
const picked = { animal: 'redPanda', outfit: 3 };
const picture = (animal, outfit) => `pictures/animals/${animal}-${outfit}.webp`;
async function load(src, alt = '') {
  const image = Object.assign(new Image(720, 840), { src, alt });
  await image.decode().catch(() => {});
  return image;
}
function choice(name, value, label, src) {
  const box = document.createElement('label');
  const input = Object.assign(document.createElement('input'), { type: 'radio', name, value });
  input.setAttribute('aria-label', label);
  input.checked = picked[name] === value;
  box.title = label;
  box.append(input, Object.assign(new Image(720, 840), { src, alt: '' }));
  return box;
}
find('#faces').append(
  ...Object.entries(ANIMALS).map(([animal, label]) => choice('animal', animal, label, picture(animal, 0))),
);
find('#outfits').append(
  ...Array.from({ length: OUTFITS }, (_, i) => choice('outfit', i, `Outfit ${i + 1}`, picture(picked.animal, i))),
);

let latest = 0;
/** The next one steps in where the last one stood, once its picture is there. */
async function dress() {
  const turn = ++latest;
  const next = await load(picture(picked.animal, picked.outfit), ANIMALS[picked.animal]);
  if (turn !== latest) return;
  const before = [...friend.children];
  friend.append(next);
  if (calm.matches) return before.forEach((image) => image.remove());
  for (const image of before)
    image
      .animate({ opacity: 0 }, { duration: 180, easing: 'ease-out', fill: 'forwards' })
      .finished.then(() => image.remove());
  next.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 180, easing: 'ease-out' });
  next.animate([{ translate: '0 5%' }, { translate: '0 0' }], { duration: 500, easing: SETTLE });
}
find('#faces').addEventListener('change', async ({ target }) => {
  picked.animal = target.value;
  find('#animal-name').value = ANIMALS[picked.animal];
  void dress();
  const { animal } = picked;
  const images = await Promise.all(Array.from({ length: OUTFITS }, (_, i) => load(picture(animal, i))));
  if (animal !== picked.animal) return;
  document.querySelectorAll('#outfits img').forEach((old, i) => old.replaceWith(images[i]));
});
find('#outfits').addEventListener('change', ({ target }) => {
  picked.outfit = Number(target.value);
  void dress();
});

// The seasons: the new one fades in on top while the last one stays underneath, so nothing shines through
const tabs = find('.tabs');
let layer = 1;
function slide() {
  const label = tabs.querySelector(':checked').parentElement;
  tabs.style.setProperty('--left', `${label.offsetLeft}px`);
  tabs.style.setProperty('--width', `${label.offsetWidth}px`);
}
new ResizeObserver(slide).observe(tabs);
async function turnTo(season) {
  slide();
  const next = find(`.place[data-season="${season}"]`);
  await next
    .querySelector('img')
    .decode()
    .catch(() => {});
  if (tabs.querySelector(':checked').value !== season) return;
  document.documentElement.dataset.season = season;
  next.style.zIndex = String(++layer);
  next.classList.add('on');
  play(next.querySelector('video'));
  const duration = calm.matches ? 0 : 900;
  await next.animate([{ opacity: 0 }, { opacity: 1 }], { duration, easing: 'ease-in-out' }).finished;
  if (document.documentElement.dataset.season !== season) return;
  for (const place of document.querySelectorAll('.place.on')) {
    if (place === next) continue;
    place.classList.remove('on');
    play(place.querySelector('video'));
  }
}
tabs.addEventListener('change', ({ target }) => void turnTo(target.value));
// Going back in the browser may bring an earlier choice along
const { value } = tabs.querySelector(':checked');
if (value !== 'summer') void turnTo(value);
