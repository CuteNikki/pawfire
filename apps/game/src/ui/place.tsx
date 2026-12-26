import { cn } from 'cn';
import { useRef, type ReactNode, type RefObject } from 'react';

import type { Session } from '@/session';

import { useMenuSpace } from './menu-space';

/**
 * The one place for the menu that the game opens with and everything in it, next to the character: always the same on a
 * wide screen, and as high as it needs to be at the bottom of a phone.
 */
export const PANEL =
  'inset-x-3 bottom-3 flex max-h-[calc(100dvh-1.5rem)] flex-col gap-5 p-6 short:gap-4 short:p-5 small:gap-4 small:p-4 md:inset-y-0 md:right-auto md:left-[max(8vw,env(safe-area-inset-left))] md:my-auto md:h-184 md:w-104 data-open:animate-none';
/** Next to it, on a wide screen. Phones on their side need all of it to type. */
export const BESIDE =
  'md:left-[max(8vw,env(safe-area-inset-left))] md:ml-104 touch:small:focus-within:left-0 touch:small:focus-within:ml-0';

/** Has the character stand in what this leaves free, for as long as it's there. */
export function Place({
  session,
  title,
  children,
}: {
  session: Session | null;
  title?: RefObject<HTMLElement | null>;
  children: ReactNode;
}) {
  const menu = useRef<HTMLDivElement>(null);
  useMenuSpace(menu, session, title);
  return (
    <div
      ref={menu}
      className={cn(
        PANEL,
        'absolute scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto rounded-xl border bg-card text-card-foreground shadow-xl',
      )}
    >
      {children}
    </div>
  );
}
