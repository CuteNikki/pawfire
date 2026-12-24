import { useEffect } from 'react';

import { useStore } from './store';

/** How long the page gets, in ms, to notice that it's another window that has taken the mouse. */
const SETTLE = 60;

/**
 * The mouse, held in place while playing, so that moving it looks around and it never ends up on another screen.
 * Browsers show how to get it back every time it's taken by surprise, but not when the game gave it back itself.
 */
class Mouse {
  /** Whether it points at something in the game instead of looking around. */
  pointing = false;
  private element: HTMLElement | null = null;
  private listeners: AbortController | null = null;
  /** What is on the screen that needs a cursor. */
  private needs = new Set<object>();
  private asking = false;

  get held() {
    return this.element !== null && document.pointerLockElement === this.element;
  }

  /** From now on, whenever nothing needs a cursor. */
  start(element: HTMLElement) {
    if (this.listeners) return;
    this.element = element;
    this.listeners = new AbortController();
    const { signal } = this.listeners;
    document.addEventListener('pointerlockchange', () => this.held || this.lose(), { signal });
    // Browsers may only let go of it for good, until the player does something. Buttons still have to be clicked.
    element.addEventListener('pointerdown', () => this.update(), { signal });
    // Once it's clear what the key opened
    window.addEventListener('keydown', ({ repeat }) => !repeat && setTimeout(() => this.update()), { signal });
    this.update();
  }

  stop() {
    this.listeners?.abort();
    this.listeners = null;
    this.update();
  }

  /** Gives the cursor back until what this returns is called. */
  lend() {
    const need = {};
    this.needs.add(need);
    this.update();
    return () => {
      this.needs.delete(need);
      this.update();
    };
  }

  private get wanted() {
    return this.listeners !== null && this.needs.size === 0 && useStore.getState().device === 'keys';
  }

  private update() {
    if (this.wanted && !this.held) void this.hold();
    if (!this.wanted && this.held) document.exitPointerLock();
  }

  private async hold() {
    if (this.asking) return;
    this.asking = true;
    try {
      await this.element?.requestPointerLock();
    } catch {
      // Too soon after the player took it back, or a browser that can't. The next click or key asks again.
    }
    this.asking = false;
    if (!this.wanted) this.update();
  }

  /** The player pressed Escape, which only the browser hears then, or went to another window. */
  private lose() {
    if (!this.wanted) return;
    setTimeout(() => {
      if (!this.wanted || this.held || !document.hasFocus()) return;
      const escape = { code: 'Escape', key: 'Escape', bubbles: true, cancelable: true };
      document.body.dispatchEvent(new KeyboardEvent('keydown', escape));
    }, SETTLE);
  }
}

export const mouse = new Mouse();

/** Gives the cursor back for as long as something on the screen needs it. */
export function useCursor(needed: boolean) {
  useEffect(() => (needed ? mouse.lend() : undefined), [needed]);
}
