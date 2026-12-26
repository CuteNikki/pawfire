import { useEffect } from 'react';

import { setDevice } from '@/device';
import type { Action } from '@/keys';
import { pad, type Button } from '@/pad';
import { useStore } from '@/store';

import { nearest, type Direction } from './nearest';

/** What the buttons do while playing, by pressing the keys for it. */
const BUTTON_ACTIONS: Partial<Record<Button, Action>> = {
  south: 'jump',
  west: 'offer',
  north: 'interact',
  east: 'accept',
  l1: 'emotes',
  r1: 'light',
  l2: 'talk',
  left: 'party',
  right: 'snowball',
  view: 'players',
};

/** The key that does the same as a button. */
function keyFor(button: Button) {
  if (button === 'menu') return 'Escape';
  const action = BUTTON_ACTIONS[button];
  return action && useStore.getState().settings.keys[action];
}

const DIRECTIONS: readonly Direction[] = ['up', 'down', 'left', 'right'];
/** How long a direction has to be held to go on by itself, and then between two steps, in ms. */
const REPEAT = { first: 380, next: 120 };
/** How far the stick has to be pushed to go through a menu. */
const PUSHED = 0.6;
/** How much of what's shown of a list goes by with one step, where there's nothing to pick in it. */
const SCROLLED = 0.3;

const press = (type: 'keydown' | 'keyup', code: string, on: Element = document.body) =>
  on.dispatchEvent(new KeyboardEvent(type, { code, key: code, bubbles: true, cancelable: true }));

const scrolls = () => (useStore.getState().settings.lessMotion ? 'instant' : 'smooth');

/** What is open on top, marked with `data-pad`: the last one on the page. */
const topLayer = () => [...document.querySelectorAll<HTMLElement>('[data-pad]')].at(-1) ?? null;

/** What a player sees of a control: its label, for the hidden inputs of swatches and choices. */
const boxOf = (element: HTMLElement) => element.closest('label') ?? element;

function move(layer: HTMLElement, direction: Direction) {
  const list = layer.querySelector('[data-scroll]');
  const step = { up: -1, down: 1, left: 0, right: 0 }[direction];
  if (list && step) {
    list.scrollBy({ top: step * list.clientHeight * SCROLLED, behavior: scrolls() });
    return;
  }
  const slider = layer.querySelector('[role=slider]:focus');
  if (slider && !step) {
    press('keydown', direction === 'left' ? 'ArrowLeft' : 'ArrowRight', slider);
    return;
  }
  const controls = [...layer.querySelectorAll<HTMLElement>('button, input, [role=slider]')].filter(
    (control) => !control.matches(':disabled') && control.checkVisibility({ visibilityProperty: true }),
  );
  const { activeElement } = document;
  const from = controls.find((control) => control === activeElement);
  const next = from
    ? controls[
        nearest(
          boxOf(from).getBoundingClientRect(),
          controls.map((control) => boxOf(control).getBoundingClientRect()),
          direction,
        )
      ]
    : (layer.querySelector<HTMLElement>('[type=submit]') ?? controls[0]);
  if (!next) return;
  next.focus({ preventScroll: true });
  boxOf(next).scrollIntoView({ block: 'nearest', behavior: scrolls() });
}

/** The tab before or after the one that's open. */
function changeTab(layer: HTMLElement, step: 1 | -1) {
  const tabs = [...layer.querySelectorAll<HTMLElement>('[role=tab]')];
  const at = tabs.findIndex((tab) => tab.dataset.state === 'active');
  // Opens as soon as it has the focus
  tabs[(at + step + tabs.length) % tabs.length]?.focus();
}

function useInMenu(layer: HTMLElement, button: Button) {
  const { activeElement } = document;
  const within = activeElement instanceof HTMLElement && layer.contains(activeElement) ? activeElement : null;
  switch (button) {
    case 'south':
      if (within?.matches('button, input')) within.click();
      else move(layer, 'down');
      break;
    case 'east':
      press('keydown', 'Escape', within ?? layer);
      break;
    case 'menu': {
      const submit = layer.querySelector<HTMLElement>('[type=submit]');
      if (submit) submit.click();
      else press('keydown', 'Escape', within ?? layer);
      break;
    }
    case 'l1':
      changeTab(layer, -1);
      break;
    case 'r1':
      changeTab(layer, 1);
  }
}

/** Where the arrows or the stick point. */
function pointed(): Direction | null {
  const held = DIRECTIONS.find((direction) => pad.held.has(direction));
  if (held) return held;
  const { x, y } = pad.walk;
  if (Math.hypot(x, y) < PUSHED) return null;
  if (Math.abs(x) > Math.abs(y)) return x > 0 ? 'right' : 'left';
  return y > 0 ? 'down' : 'up';
}

/** Plays the game, and goes through its menus, with a controller. */
export function usePad() {
  const { deadZone, swapSticks } = useStore((state) => state.settings);
  useEffect(() => {
    pad.rest = deadZone / 100;
    pad.swapped = swapSticks;
  }, [deadZone, swapSticks]);

  useEffect(() => {
    /** The keys that are down because of a button. */
    const down = new Map<Button, string>();
    const stop = pad.listen((button, pressed) => {
      const key = keyFor(button);
      if (!pressed) {
        const held = down.get(button);
        down.delete(button);
        if (held) press('keyup', held);
        return;
      }
      const layer = topLayer();
      // A wheel takes care of the rest itself
      const isWheel = layer?.dataset.pad === 'wheel';
      if (layer && !isWheel) useInMenu(layer, button);
      else if (key && (!isWheel || button === 'l1' || button === 'north' || button === 'west')) {
        down.set(button, key);
        press('keydown', key);
      }
    });

    let direction: Direction | null = null;
    let nextAt = 0;
    let frame = 0;
    const update = (now: number) => {
      frame = requestAnimationFrame(update);
      if (pad.poll()) setDevice('pad');
      const layer = topLayer();
      pad.mode = !layer ? 'play' : layer.dataset.pad === 'look' ? 'look' : 'menu';
      const before = direction;
      direction = layer && layer.dataset.pad !== 'wheel' ? pointed() : null;
      if (!layer || !direction) return;
      if (direction === before && now < nextAt) return;
      nextAt = now + (direction === before ? REPEAT.next : REPEAT.first);
      move(layer, direction);
    };
    frame = requestAnimationFrame(update);
    return () => {
      stop();
      cancelAnimationFrame(frame);
    };
  }, []);
}
