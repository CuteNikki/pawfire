import { TEXT_SIZES } from './settings';
import { useStore } from './store';

/** The color browsers put around the page on phones, the same as behind the paw in index.html. */
const AROUND = { light: '#fbe3c4', dark: '#2b2030' };

/** Has the interface light or dark, as the player wants it or as everything else on their device is, and as large. */
export function startTheme() {
  const prefersDark = window.matchMedia('(prefers-color-scheme: dark)');
  const around = document.querySelector<HTMLMetaElement>('meta[name="theme-color"]');
  const update = () => {
    const { theme, textSize, lessMotion } = useStore.getState().settings;
    const isDark = theme === 'system' ? prefersDark.matches : theme === 'dark';
    // index.html does the same for while it's loading
    document.documentElement.classList.toggle('dark', isDark);
    document.documentElement.style.setProperty('--text-scale', String(TEXT_SIZES[textSize]));
    document.documentElement.toggleAttribute('data-calm', lessMotion);
    if (around) around.content = AROUND[isDark ? 'dark' : 'light'];
  };
  update();
  prefersDark.addEventListener('change', update);
  useStore.subscribe(({ settings }, before) => settings !== before.settings && update());
}
