import { findHateful, type Found } from './word-filter';

/** How long a word can go on from what someone wrote before, in ms, and from how much of that. */
const GOES_ON = 30_000;
const REMEMBERED = 40;

/** What one player wrote last, as a word can be written over several lines. */
export class Talk {
  private last: { to: string; text: string; at: number } | null = null;

  /** Looks for hateful words in what they write now. If there are any, nobody gets it. `to` is who would. */
  find(text: string, to: string, now: number): Found {
    const { last } = this;
    const before = last?.to === to && now - last.at < GOES_ON ? last.text : '';
    const found = findHateful(text, before);
    if (found) return found;
    const all = before ? `${before} ${text}` : text;
    // The rest of a word that was cut off is none
    this.last = { to, text: all.length > REMEMBERED ? all.slice(-REMEMBERED).replace(/^\S*\s/, '') : all, at: now };
    return null;
  }
}
