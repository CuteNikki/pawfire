import { useEffect, useRef } from 'react';

import { sounds } from './sounds';

/** What can be clicked. Links and rows of a list are buttons too. */
const CLICKABLE = 'button, a[href], [role=tab], [role=switch], label';
/** What sounds when the mouse gets to it. Other labels are only text. */
const POINTABLE =
  'button, a[href], [role=tab], [role=switch], label:has(input[type=radio]), label:has(input[type=checkbox])';
/** What belongs together is only heard once, within this long in ms. */
const SAME = 120;

/** When a click was heard, and a menu that opened or closed. */
let clickedAt = -Infinity;
let menuAt = -Infinity;

/** Has everything that can be clicked make a sound, wherever it is. */
export function startInterfaceSounds() {
  document.addEventListener(
    'click',
    ({ target }) => {
      if (!(target instanceof Element)) return;
      const clicked = target.closest(CLICKABLE);
      // A label clicks on what it's for as well
      if (!clicked || (clicked instanceof HTMLLabelElement && clicked.control)) {
        if (!(target instanceof HTMLInputElement && ['radio', 'checkbox'].includes(target.type))) return;
      }
      const now = performance.now();
      if (clicked?.role === 'switch') {
        clickedAt = now;
        sounds.play(clicked.ariaChecked === 'true' ? 'switchOff' : 'switchOn');
        return;
      }
      // Once it's done, as a menu that opens or closes with it is heard instead
      setTimeout(() => {
        if (menuAt >= now) return;
        clickedAt = now;
        sounds.play('click');
      });
    },
    { capture: true },
  );
  document.addEventListener('pointerover', ({ target, relatedTarget, pointerType }) => {
    if (pointerType !== 'mouse' || !(target instanceof Element)) return;
    const pointed = target.closest(POINTABLE);
    if (!pointed || pointed.matches(':disabled') || (relatedTarget instanceof Node && pointed.contains(relatedTarget)))
      return;
    // Not for what just came up under the mouse
    if (performance.now() - Math.max(menuAt, clickedAt) > SAME) sounds.play('tick');
  });
}

/** A menu opens or closes, unless the click for it has already been heard. */
function playMenu(open: boolean) {
  const now = performance.now();
  if (now - clickedAt <= SAME) return;
  menuAt = now;
  sounds.play(open ? 'open' : 'close');
}

/** Has a menu be heard when it opens and closes. */
export function useMenuSound(open: boolean) {
  const before = useRef(open);
  useEffect(() => {
    if (open !== before.current) playMenu(open);
    before.current = open;
  }, [open]);
}
