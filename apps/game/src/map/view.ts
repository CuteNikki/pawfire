/** What a window onto a map shows. Everything is in parts of the window's width, or its height. */
export interface View {
  /** How much larger the map is than the window. */
  zoom: number;
  /** Where its top left corner is: 0 or less, as there's nothing next to it to see. */
  x: number;
  y: number;
}

interface Spot {
  x: number;
  y: number;
}

/** All of it at once, and as close as there's something to see. */
export const ZOOM = { least: 1, most: 6 };
export const WHOLE: View = { zoom: ZOOM.least, x: 0, y: 0 };

const within = (value: number, least: number, most: number) => Math.min(most, Math.max(least, value));

const inside = ({ zoom, x, y }: View): View => ({ zoom, x: within(x, 1 - zoom, 0), y: within(y, 1 - zoom, 0) });

export const moved = ({ zoom, x, y }: View, by: Spot) => inside({ zoom, x: x + by.x, y: y + by.y });

/** Closer or further away, while what's at a spot in the window stays there. */
export function zoomed(view: View, times: number, at: Spot) {
  const zoom = within(view.zoom * times, ZOOM.least, ZOOM.most);
  const grown = zoom / view.zoom;
  return inside({ zoom, x: at.x - (at.x - view.x) * grown, y: at.y - (at.y - view.y) * grown });
}

/** With a spot on the map in the middle, as far as the map goes. The spot is in parts of the map. */
export const centered = (zoom: number, on: Spot) => inside({ zoom, x: 0.5 - on.x * zoom, y: 0.5 - on.y * zoom });

/** Some of the way from one to the other: 0 is still the first one, and 1 the second. */
export const between = (a: View, b: View, part: number): View => ({
  zoom: a.zoom + (b.zoom - a.zoom) * part,
  x: a.x + (b.x - a.x) * part,
  y: a.y + (b.y - a.y) * part,
});
