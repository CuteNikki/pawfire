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

/** Shows with someone whose microphone is on, and fills up with how loud they are. */
export class MicrophoneMeter {
  readonly element = document.createElement('div');
  private fill = document.createElement('div');

  constructor() {
    this.element.className = 'player-microphone';
    this.element.innerHTML = LINES;
    this.fill.className = 'player-microphone-fill';
    this.fill.innerHTML = draw('fill="currentColor"', INSIDE);
    // Below the lines
    this.element.prepend(this.fill);
    this.show(null);
  }

  show(heard: Heard | null) {
    this.element.hidden = heard === null;
    const from = FULL.bottom - (FULL.bottom - FULL.top) * (heard?.level ?? 0);
    this.fill.style.clipPath = `inset(${(from / SIZE) * 100}% 0 0 0)`;
  }
}
