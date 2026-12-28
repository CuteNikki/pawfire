import { drawLines } from './icon';

/** How many messages of someone there are at once. The oldest makes room for a new one. */
const MOST = 4;
/** How long a message stays, in seconds: enough to notice it, and to read that many letters a second. */
const SHOWN = { least: 6, notice: 2, letters: 15 };

/** Long ones stay longer, in seconds. */
export const readingTime = (text: string) => Math.max(SHOWN.least, SHOWN.notice + text.length / SHOWN.letters);

type Words = (string | Node)[];
/** For everyone, for one of them, or from the game itself, as something doesn't work. */
type Kind = 'usual' | 'whisper' | 'warning';
interface Bubble {
  element: HTMLElement;
  /** How long it still stays, in seconds. */
  left: number;
}

/** They say what kind it is to those who don't see its color. */
const ICONS: Partial<Record<Kind, string>> = {
  whisper: drawLines('<rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>'),
  warning: drawLines(
    '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/><path d="M12 9v4"/><path d="M12 17h.01"/>',
  ),
};

function makeBubble(words: Words, kind: Kind) {
  const element = document.createElement('div');
  element.className = 'player-bubble';
  element.dataset.kind = kind;
  // The words apart from the bubble, as a cut off line would show in the bubble's padding
  const text = document.createElement('div');
  text.className = 'player-bubble-text';
  text.innerHTML = ICONS[kind] ?? '';
  text.append(...words);
  element.append(text);
  return element;
}

/** Three dots, for a message that isn't there yet. */
function makeDots() {
  const element = document.createElement('div');
  element.className = 'player-bubble player-typing';
  element.append(...Array.from({ length: 3 }, () => document.createElement('span')));
  return element;
}

/** What someone says, above their head: the last few messages, the newest at the bottom, and below them a remark. */
export class Bubbles {
  private said: Bubble[] = [];
  private remark: Bubble | null = null;
  /** Where the next message will be, while they write it. */
  private dots: HTMLElement | null = null;

  /** They go right above `below`. */
  constructor(private below: Element) {}

  get areShown() {
    return this.said.length > 0 || this.remark !== null || this.dots !== null;
  }

  say(words: Words, seconds: number, whispered: boolean) {
    if (this.said.length === MOST) this.said.shift()?.element.remove();
    const element = makeBubble(words, whispered ? 'whisper' : 'usual');
    (this.dots ?? this.remark?.element ?? this.below).before(element);
    this.said.push({ element, left: seconds });
  }

  /** Whether they are writing something. */
  set areTyping(on: boolean) {
    if (on === (this.dots !== null)) return;
    this.dots?.remove();
    this.dots = on ? makeDots() : null;
    if (this.dots) (this.remark?.element ?? this.below).before(this.dots);
  }

  /** Something short about what they do, such as what they caught. There's only one, so the next takes its place. */
  tell(words: Words, seconds: number, kind: Kind = 'usual') {
    this.hush();
    const element = makeBubble(words, kind);
    this.below.before(element);
    this.remark = { element, left: seconds };
  }

  /** Takes the remark away. What was said stays. */
  hush() {
    this.remark?.element.remove();
    this.remark = null;
  }

  update(seconds: number) {
    if (this.remark && (this.remark.left -= seconds) <= 0) this.hush();
    if (!this.said.length) return;
    for (const bubble of this.said) if ((bubble.left -= seconds) <= 0) bubble.element.remove();
    this.said = this.said.filter(({ left }) => left > 0);
  }
}
