import { MessageCircle } from 'lucide-react';
import { useEffect, useRef } from 'react';

import { partyOthers } from '@/party';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Chat } from './chat';
import { CHAT_INPUT } from './chat-field';
import { RoundButton } from './round-button';

/** Whether something is in the chat, which stays there next to what's open in the menu. */
export const isInChat = (target: EventTarget | null) =>
  target instanceof Element && target.closest('[data-chat]') !== null;

/**
 * The chat in the menu that the game opens with, for friends and the party: in the corner next to the menu, or above it on
 * narrow screens. `className` keeps it out of where the menu is.
 */
export function MenuChat({ session, className }: { session: Session; className: string }) {
  const whole = useRef<HTMLDivElement>(null);
  /** Whether there's someone to write to, or something to read. */
  const isUseful = useStore(
    ({ party, friends, chat }) =>
      partyOthers({ party }).length > 0 ||
      (friends?.friends.some(({ isOnline, takesWhispers }) => isOnline && takesWhispers) ?? false) ||
      chat.some(({ from }) => from !== null),
  );

  // Escape goes back to where they were in the menu, for the keys to go on from there
  useEffect(() => {
    const element = whole.current;
    if (!element) return;
    let before: HTMLElement | null = null;
    const listeners = new AbortController();
    const { signal } = listeners;
    element.addEventListener(
      'focusin',
      ({ relatedTarget }) => {
        if (relatedTarget instanceof HTMLElement && !element.contains(relatedTarget)) before = relatedTarget;
      },
      { signal },
    );
    element.addEventListener(
      'keydown',
      ({ key }) => {
        if (key === 'Escape' && !element.contains(document.activeElement) && before?.isConnected) before.focus();
      },
      { signal },
    );
    return () => listeners.abort();
  }, []);

  return (
    <div
      ref={whole}
      data-chat
      className={`group/menu-chat pointer-events-none absolute inset-0 flex flex-col items-end justify-end gap-2 screen-edges focus-within:z-60 max-md:flex-col-reverse ${className}`}
    >
      <div className='flex w-full max-w-sm'>
        <Chat session={session} />
      </div>
      {/* As high as the logo that it's next to there */}
      {isUseful && (
        <div className='group-focus-within/menu-chat:hidden max-md:py-1.5'>
          <RoundButton label='Chat' asChild>
            <label htmlFor={CHAT_INPUT}>
              <MessageCircle />
            </label>
          </RoundButton>
        </div>
      )}
    </div>
  );
}
