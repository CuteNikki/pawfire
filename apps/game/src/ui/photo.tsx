import { useEffect, useState } from 'react';

import { useStore } from '@/store';

import { useKey, useKeyName } from './use-key';

/** How long it says how to get everything back, in ms. */
const SAYS = 3000;
/** A touch that's no longer than this, in ms, and goes no further, in pixels, isn't meant to walk or to look around. */
const TAP = { lasts: 250, moves: 10 };

const end = () => useStore.setState({ isPhoto: false });

/** Hides everything but the world, `paused` while something is open. */
export function Photo({ paused }: { paused: boolean }) {
  const isPhoto = useStore((state) => state.isPhoto);
  const isHidden = isPhoto && !paused;
  useKey('photo', () => useStore.setState({ isPhoto: !isPhoto }));

  useEffect(() => {
    document.documentElement.toggleAttribute('data-photo', isHidden);
    return () => document.documentElement.removeAttribute('data-photo');
  }, [isHidden]);
  // Not at the next camp, or in the menu
  useEffect(() => end, []);

  // Without keys, a tap brings everything back
  useEffect(() => {
    if (!isHidden) return;
    let touch: { x: number; y: number; at: number } | null = null;
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'pointerdown',
      ({ pointerType, isPrimary, clientX, clientY, timeStamp }) => {
        touch = pointerType !== 'mouse' && isPrimary ? { x: clientX, y: clientY, at: timeStamp } : null;
      },
      { signal, capture: true },
    );
    window.addEventListener(
      'pointerup',
      ({ clientX, clientY, timeStamp }) => {
        if (!touch) return;
        const { x, y, at } = touch;
        if (timeStamp - at < TAP.lasts && Math.hypot(clientX - x, clientY - y) < TAP.moves) end();
      },
      { signal, capture: true },
    );
    return () => listeners.abort();
  }, [isHidden]);

  return isPhoto && <Hint />;
}

/** How to get everything back, for a moment. */
function Hint() {
  const device = useStore((state) => state.device);
  const key = useKeyName('photo');
  const [says, setSays] = useState(true);
  useEffect(() => {
    const timer = setTimeout(() => setSays(false), SAYS);
    return () => clearTimeout(timer);
  }, []);
  if (!says) return null;
  const how = { touch: 'Tap the screen', keys: `Press ${key}`, pad: 'Open the menu' }[device];
  return (
    <output className='visible absolute top-1/2 left-1/2 w-max max-w-[calc(100vw-2rem)] -translate-1/2 rounded-full bg-card px-4 py-2 text-center text-sm font-bold shadow-md'>
      {how} to bring everything back
    </output>
  );
}
