import { useEffect, useEffectEvent } from 'react';

import { isForInterface } from '@/game/controls';
import { codeOf, nameOfKey, type Action } from '@/keys';
import { useStore } from '@/store';

interface Options {
  /** Whether it does anything now. */
  on?: boolean;
  /** Once the key is let go of, or the window is left. */
  onLift?: () => void;
}

/** Does something as soon as its key is pressed while playing. */
export function useKey(action: Action, onPress: () => void, { on = true, onLift }: Options = {}) {
  const code = useStore((state) => state.settings.keys[action]);
  const press = useEffectEvent(onPress);
  const lift = useEffectEvent(() => onLift?.());

  useEffect(() => {
    if (!on) return;
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        if (codeOf(event) !== code || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        // Or Tab would go through the buttons as well
        event.preventDefault();
        if (!event.repeat) press();
      },
      { signal },
    );
    // Wherever that happens
    window.addEventListener('keyup', (event) => codeOf(event) === code && lift(), { signal });
    window.addEventListener('blur', () => lift(), { signal });
    return () => listeners.abort();
  }, [code, on]);
}

/** What is written on the key for something. */
export const useKeyName = (action: Action) =>
  useStore(({ settings, layout }) => nameOfKey(settings.keys[action], layout));
