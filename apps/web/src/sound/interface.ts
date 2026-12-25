import { useEffect, useRef } from 'react';

import { sounds } from './sounds';

/** What can be clicked. Links and rows of a list are buttons too. */
const CLICKABLE = 'button, a[href], [role=tab], [role=switch], label';
/** A menu that was opened or closed with a click has already been heard, for this long in ms. */
const SAME = 120;

let clickedAt = -Infinity;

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
      clickedAt = performance.now();
      if (clicked?.role === 'switch') sounds.play(clicked.ariaChecked === 'true' ? 'switchOff' : 'switchOn');
      else sounds.play('click');
    },
    { capture: true },
  );
}

/** A menu opens or closes, unless that's what was just clicked for. */
function playMenu(open: boolean) {
  if (performance.now() - clickedAt > SAME) sounds.play(open ? 'open' : 'close');
}

/** Has a menu be heard when it opens and closes. */
export function useMenuSound(open: boolean) {
  const before = useRef(open);
  useEffect(() => {
    if (open !== before.current) playMenu(open);
    before.current = open;
  }, [open]);
}
