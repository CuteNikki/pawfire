import type { Report } from './report';

/** What there is of a report while it's being made, which stays if the browser starts the page again. */
const TRAIL = 'campfire:benchmark';

interface Trail {
  /** What it's doing right now. */
  at: string;
  report: Report;
}

export function leaveTrail(trail: Trail) {
  try {
    sessionStorage.setItem(TRAIL, JSON.stringify(trail));
  } catch {
    // Then nobody can tell
  }
}
export const endTrail = () => sessionStorage.removeItem(TRAIL);

// Whoever loads the page anew or leaves means it, and browsers that run out of memory don't say so
window.addEventListener('pagehide', endTrail);

/** What there was before the browser started the page again in the middle of it, as phones do when it needs too much memory. */
export function followTrail(): Report | null {
  try {
    const { at, report } = JSON.parse(sessionStorage.getItem(TRAIL) ?? '') as Trail;
    endTrail();
    return { ...report, stopped: { at, why: 'browser' } };
  } catch {
    return null;
  }
}
