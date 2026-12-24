import { pad } from './pad';
import { useStore } from './store';

/** What the player plays with, which decides the hints they see. */
export type Device = 'keys' | 'pad' | 'touch';

export function setDevice(device: Device) {
  document.documentElement.dataset.device = device;
  if (useStore.getState().device !== device) useStore.setState({ device });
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

/** A little shake, for what shouldn't be missed. */
export function buzz() {
  const { device } = useStore.getState();
  if (device === 'pad') pad.rumble();
  // iPhones can't
  if (device === 'touch' && 'vibrate' in navigator) navigator.vibrate(180);
}
