import { useTheme } from 'next-themes';
import { useSyncExternalStore } from 'react';

/** What the pictures show: the camp by day on light pages, and by night on dark ones. */
export type Time = 'day' | 'night';

const never = () => () => {};

/** Null until it's known, as only the browser knows which theme was picked. */
export function useTime(): Time | null {
  const { resolvedTheme } = useTheme();
  const isInBrowser = useSyncExternalStore(
    never,
    () => true,
    () => false,
  );
  if (!isInBrowser) return null;
  return resolvedTheme === 'dark' ? 'night' : 'day';
}
