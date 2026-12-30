import type { Camp } from './camp';
import type { StoredCamp } from './camp-store';

type Kept = Pick<StoredCamp, 'about' | 'sky'>;

/** After how long it tries again when the database wasn't there, in ms. */
const RETRY = 10_000;

/** Remembers a camp, for it to be the same after a restart. The camp never waits for that. */
export class CampKeeper {
  private known: Pick<Camp, 'about' | 'sky'>;
  private busy = false;
  private nextTry = 0;

  /** With `load`, the camp has opened as a new one, and becomes what it was once that answers. */
  constructor(
    private camp: Camp,
    private save: (camp: Camp) => Promise<void>,
    private load: (() => Promise<Kept | null>) | null = null,
  ) {
    this.known = { about: camp.about, sky: camp.sky };
  }

  /** Whether nothing about it has changed since it was saved. Its parts are never changed, only replaced. */
  get isSaved() {
    return this.known.about === this.camp.about && this.known.sky === this.camp.sky;
  }

  /** Saves the camp if there's something new. For calling again and again. */
  async update() {
    if (this.busy || performance.now() < this.nextTry) return;
    this.busy = true;
    try {
      if (this.load) await this.restore(this.load);
      if (!this.isSaved) {
        const { about, sky } = this.camp;
        await this.save(this.camp);
        this.known = { about, sky };
      }
    } catch (error) {
      this.nextTry = performance.now() + RETRY;
      console.error('A camp could not be remembered:', error instanceof Error ? error.message : error);
    } finally {
      this.busy = false;
    }
  }

  private async restore(load: () => Promise<Kept | null>) {
    const kept = await load();
    this.load = null;
    // Whoever has changed it in the meantime wants it that way
    if (!kept || !this.isSaved) return;
    this.camp.restoreSky(kept.sky);
    this.camp.restoreAbout(kept.about);
    this.known = { about: this.camp.about, sky: this.camp.sky };
  }
}
