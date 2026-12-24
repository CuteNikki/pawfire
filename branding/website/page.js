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
const OUTFITS = [0, 1, 2, 3];
const calm = matchMedia('(prefers-reduced-motion: reduce)');

// The seasons
const hero = document.querySelector('.hero');
hero.addEventListener('change', ({ target }) => {
  hero.dataset.season = target.value;
});

// Who you are
const friend = document.querySelector('#friend');
const picked = { animal: 'redPanda', outfit: 3 };
const picture = (animal, outfit) => `pictures/animals/${animal}-${outfit}.webp`;

function choice(name, value, label, src) {
  const box = document.createElement('label');
  const input = Object.assign(document.createElement('input'), { type: 'radio', name, value });
  input.setAttribute('aria-label', label);
  input.checked = String(picked[name]) === String(value);
  box.title = label;
  box.append(input, Object.assign(new Image(720, 840), { src, alt: '' }));
  return box;
}
const faces = document.querySelector('#faces');
faces.append(...Object.entries(ANIMALS).map(([animal, label]) => choice('animal', animal, label, picture(animal, 0))));
const outfits = document.querySelector('#outfits');
outfits.append(
  ...OUTFITS.map((outfit) => choice('outfit', outfit, `Outfit ${outfit + 1}`, picture(picked.animal, outfit))),
);

function dress() {
  friend.src = picture(picked.animal, picked.outfit);
  friend.alt = ANIMALS[picked.animal];
  friend.classList.remove('hop');
  void friend.offsetWidth;
  friend.classList.add('hop');
}
faces.addEventListener('change', ({ target }) => {
  picked.animal = target.value;
  outfits.querySelectorAll('img').forEach((image, outfit) => (image.src = picture(picked.animal, outfit)));
  dress();
});
outfits.addEventListener('change', ({ target }) => {
  picked.outfit = Number(target.value);
  dress();
});
friend.alt = ANIMALS[picked.animal];

// Nothing moves by itself for those who asked for that
const film = document.querySelector('video');
const rest = () => {
  film.controls = calm.matches;
  if (calm.matches) film.pause();
  else void film.play().catch(() => (film.controls = true));
};
calm.addEventListener('change', rest);
rest();
