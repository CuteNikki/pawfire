import { publicOnly } from '../address';

/** How many camps that don't exist can be asked for a minute from one address, as many as there can be wrong codes for signing in. */
const MOST = 10;

/**
 * Keeps anyone from finding camps by trying codes. The same one again only counts once: it's a link to a camp that's gone, which a whole
 * class may open. Whoever tried too many gets no answer about right ones either, or that would tell which they are. Nothing counts from
 * where everyone may seem to be, or one person trying codes would keep all others from their camps.
 */
export class WrongCodes {
  private tried = new Map<string, Set<string>>();

  constructor() {
    setInterval(() => this.tried.clear(), 60_000).unref();
  }

  /** For asking once it's known whether there is such a camp, as many could be looked for at the same time. */
  isOver(address: string | null) {
    const home = publicOnly(address);
    return home !== null && (this.tried.get(home)?.size ?? 0) >= MOST;
  }

  add(address: string | null, code: string) {
    const home = publicOnly(address);
    if (home !== null) this.tried.set(home, (this.tried.get(home) ?? new Set()).add(code));
  }
}
