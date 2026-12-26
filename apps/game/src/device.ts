import { saveLayout } from './layout';
import { pad } from './pad';
import { useStore } from './store';

/** What the player plays with, which decides the hints they see. */
export type Device = 'keys' | 'pad' | 'touch';

export function setDevice(device: Device) {
  document.documentElement.dataset.device = device;
  if (useStore.getState().device === device) return;
  useStore.setState({ device, ...(device === 'pad' && { hasPad: true }) });
}

/** Notices when the player goes on with something else. */
export function watchDevice(signal: AbortSignal) {
  setDevice(useStore.getState().device);
  window.addEventListener(
    'pointerdown',
    ({ pointerType }) => setDevice(pointerType === 'touch' || pointerType === 'pen' ? 'touch' : 'keys'),
    { signal, capture: true },
  );
  window.addEventListener(
    'keydown',
    ({ isTrusted, target }) => {
      // Phones type with keys too, and a controller presses them for the game
      if (isTrusted && !(target instanceof HTMLInputElement && target.type !== 'radio')) setDevice('keys');
    },
    { signal, capture: true },
  );
}

/** iPhones can't, and neither can computers without a controller. */
export const canVibrate = 'vibrate' in navigator;

/** A little shake, for what shouldn't be missed. */
export function buzz() {
  const { device, settings } = useStore.getState();
  if (!settings.vibration) return;
  if (device === 'pad') pad.rumble();
  if (device === 'touch' && canVibrate) navigator.vibrate(180);
}

/** Those with something else on them in other countries. */
const VARIES = /^(Key[A-Z]|Backquote|Minus|Equal|Bracket|Semicolon|Quote|Backslash|Comma|Period|Slash|Intl)/;

/** Only some browsers tell. */
type WithKeyboard = Navigator & { keyboard?: { getLayoutMap?: () => Promise<Iterable<[code: string, key: string]>> } };

function learn(keys: Iterable<[code: string, key: string]>) {
  const { layout } = useStore.getState();
  const found = [...keys].filter(([code, key]) => VARIES.test(code) && [...key].length === 1);
  // An ß would become two letters
  const news = found
    .map(([code, key]) => [code, key.toUpperCase().length === 1 ? key.toUpperCase() : key] as const)
    .filter(([code, key]) => layout[code] !== key);
  if (!news.length) return;
  const next = { ...layout, ...Object.fromEntries(news) };
  useStore.setState({ layout: next });
  saveLayout(next);
}

/** Asks the browser what is on the keys, and learns it from the player's typing where it doesn't tell. */
export function watchLayout(signal: AbortSignal) {
  (navigator as WithKeyboard).keyboard
    ?.getLayoutMap?.()
    .then(learn)
    // Not in a frame of another page, which is fine
    .catch(() => {});
  window.addEventListener(
    'keydown',
    (event) => {
      const isPlain = !event.shiftKey && !event.ctrlKey && !event.metaKey && !event.altKey;
      if (isPlain && !event.repeat && !event.getModifierState('CapsLock')) learn([[event.code, event.key]]);
    },
    { signal, capture: true },
  );
}
