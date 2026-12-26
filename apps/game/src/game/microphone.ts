import type { Heard } from '@/voice/sound';

import { drawIcon, drawLines, ICON_SIZE } from './icon';

/** The part of the icon that fills up, and where that is. */
const INSIDE = '<rect x="9" y="2" width="6" height="13" rx="3"/>';
const FULL = { top: 2, bottom: 15 };

const LINES = drawLines(`<path d="M12 19v3"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>${INSIDE}`);

/** Strikes it through, with a gap around it. */
const STRUCK = '<path d="M3 3l18 18"/>';
const SLASH = drawIcon(
  'class="player-microphone-slash" fill="none" stroke-linecap="round"',
  `<g stroke="var(--back)" stroke-width="6">${STRUCK}</g><g stroke="currentColor" stroke-width="2">${STRUCK}</g>`,
);

/** Shows with someone whose microphone is on, and fills up with how loud they are. It's struck through for those who are muted. */
export class MicrophoneMeter {
  readonly element = document.createElement('div');
  private fill = document.createElement('div');

  constructor() {
    this.element.className = 'player-microphone';
    this.element.innerHTML = LINES + SLASH;
    this.fill.className = 'player-microphone-fill';
    this.fill.innerHTML = drawIcon('fill="currentColor"', INSIDE);
    // Below the lines
    this.element.prepend(this.fill);
    this.show(null);
  }

  show(heard: Heard | null) {
    this.element.hidden = heard === null;
    this.element.toggleAttribute('data-silenced', heard?.isSilenced === true);
    const from = FULL.bottom - (FULL.bottom - FULL.top) * (heard?.level ?? 0);
    this.fill.style.clipPath = `inset(${(from / ICON_SIZE) * 100}% 0 0 0)`;
  }
}
