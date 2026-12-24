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
/** How long each season stays before the next one, in ms. */
const SEASON = 5000;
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
for (const film of document.querySelectorAll('video')) {
  let seen = false;
  const update = () => {
    if (!seen || calm.matches) return film.pause();
    const file = (tall.matches && film.dataset.tall) || film.dataset.wide;
    if (film.getAttribute('src') !== file) film.src = file;
    // It isn't allowed to while saving battery: then its picture stays
    film.play().catch(() => {});
  };
  film.addEventListener('playing', () => film.classList.add('on'));
  watch(film, (now) => {
    seen = now;
    update();
  });
  calm.addEventListener('change', update);
  tall.addEventListener('change', update);
}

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

// The seasons, which go on by themselves until one is picked
const tabs = find('.tabs');
const year = find('.year');
const seasons = [...tabs.querySelectorAll('input')];
function slide() {
  const label = tabs.querySelector(':checked').parentElement;
  tabs.style.setProperty('--left', `${label.offsetLeft}px`);
  tabs.style.setProperty('--width', `${label.offsetWidth}px`);
}
new ResizeObserver(slide).observe(tabs);
/** The new one fades in on top while the last one stays underneath, so nothing shines through. */
async function turnTo(season) {
  slide();
  const next = year.querySelector(`[data-season="${season}"]`);
  if (next === year.lastElementChild) return;
  await next.decode().catch(() => {});
  if (tabs.querySelector(':checked').value !== season) return;
  year.lastElementChild.alt = '';
  next.alt = `The camp in ${season}`;
  year.append(next);
  if (!calm.matches) next.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 1100, easing: 'ease-in-out' });
}
let timer = 0;
let chosen = false;
let near = false;
const goOn = () => {
  clearInterval(timer);
  if (chosen || !near || calm.matches) return;
  timer = setInterval(() => {
    const next = seasons[(seasons.findIndex((input) => input.checked) + 1) % seasons.length];
    next.checked = true;
    void turnTo(next.value);
  }, SEASON);
};
watch(year, (seen) => {
  near = seen;
  if (seen) for (const image of year.children) image.loading = 'eager';
  goOn();
});
tabs.addEventListener('change', ({ target }) => {
  chosen = true;
  goOn();
  void turnTo(target.value);
});
