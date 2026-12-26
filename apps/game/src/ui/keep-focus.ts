import type { MouseEvent } from 'react';

/**
 * For what's next to a text field: without it, the field would lose the focus, and a phone would close its keyboard.
 * Never on `pointerdown`, as iPhones then forget about the tap.
 */
export const keepsFocus = { onMouseDown: (event: MouseEvent) => event.preventDefault() };
