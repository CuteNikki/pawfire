const SAVED = 'campfire:layout';
/** What is written on the player's keys, as far as it's known, by where they are. */
export type Layout = Readonly<Record<string, string>>;

export function readLayout(): Layout {
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(SAVED) ?? '{}');
    if (typeof saved !== 'object' || saved === null) return {};
    return Object.fromEntries(Object.entries(saved).filter(([, key]) => typeof key === 'string'));
  } catch {
    return {};
  }
}

export function saveLayout(layout: Layout) {
  try {
    localStorage.setItem(SAVED, JSON.stringify(layout));
  } catch {
    // Then it's learned again next time
  }
}
