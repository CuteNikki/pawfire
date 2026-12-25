'use client';

import { Monitor, Moon, Sun } from 'lucide-react';
import { useTheme } from 'next-themes';
import { useSyncExternalStore } from 'react';

const THEMES = [
  { value: 'system', label: 'As your device', icon: Monitor },
  { value: 'light', label: 'Light', icon: Sun },
  { value: 'dark', label: 'Dark', icon: Moon },
];

const never = () => () => {};

/** Light, dark, or whatever the device is set to. */
export function ThemeSwitch() {
  const { theme, setTheme } = useTheme();
  // Only the browser knows what was picked
  const isInBrowser = useSyncExternalStore(
    never,
    () => true,
    () => false,
  );
  return (
    <fieldset className='flex w-fit rounded-full bg-accent p-1'>
      <legend className='sr-only'>Colors of this website</legend>
      {THEMES.map(({ value, label, icon: Icon }) => (
        <label
          key={value}
          title={label}
          className='grid size-9 cursor-pointer place-items-center rounded-full text-muted-foreground transition-colors hover:text-foreground has-checked:bg-foreground/12 has-checked:text-foreground'
        >
          <input
            type='radio'
            name='theme'
            aria-label={label}
            checked={isInBrowser && theme === value}
            onChange={() => setTheme(value)}
            className='sr-only'
          />
          <Icon aria-hidden className='size-4.5' />
        </label>
      ))}
    </fieldset>
  );
}
