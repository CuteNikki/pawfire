/** What a new player has to know. */
export const FIRST_CONTROLS = [
  ['WASD', 'Walk'],
  ['Tap WASD', 'Turn'],
  ['Shift', 'Run'],
  ['Space', 'Jump'],
  ['Drag', 'Look around'],
  ['Q', 'Emotes'],
  ['E', 'Interact'],
  ['Enter', 'Chat'],
] as const;

/** The rest, which the game shows when there's a use for it, or which nobody needs. */
export const MORE_CONTROLS = [
  ['Scroll', 'Zoom'],
  ['1 to 6', 'Emotes, right away'],
  ['F', "Do what's offered"],
  ['R', 'Accept a hug'],
  ['Tab', 'See who is here'],
  ['Esc', 'Menu'],
] as const;
