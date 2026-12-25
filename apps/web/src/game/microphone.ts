import type { Heard } from '@/voice/sound';

/** The icon, and where the part of it is that fills up. It's Lucide's, as in the interface, which this isn't a part of. */
const SIZE = 24;
const INSIDE = '<rect x="9" y="2" width="6" height="13" rx="3"/>';
const FULL = { top: 2, bottom: 15 };

const draw = (attributes: string, shapes: string) =>
  `<svg viewBox="0 0 ${SIZE} ${SIZE}" ${attributes} aria-hidden="true">${shapes}</svg>`;
const LINES = draw(
  'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"',
  `<path d="M12 19v3"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>${INSIDE}`,
);

/** Strikes it through, with a gap around it. */
const STRUCK = '<path d="M3 3l18 18"/>';
const SLASH = draw(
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
    this.fill.innerHTML = draw('fill="currentColor"', INSIDE);
    // Below the lines
    this.element.prepend(this.fill);
    this.show(null);
  }

  show(heard: Heard | null) {
    this.element.hidden = heard === null;
    this.element.toggleAttribute('data-silenced', heard?.isSilenced === true);
    const from = FULL.bottom - (FULL.bottom - FULL.top) * (heard?.level ?? 0);
    this.fill.style.clipPath = `inset(${(from / SIZE) * 100}% 0 0 0)`;
  }
}
