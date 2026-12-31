'use client';

import { cn } from 'cn';
import { Dialog } from 'radix-ui';
import type { ComponentProps } from 'react';

export const Sheet = Dialog.Root;
export const SheetTrigger = Dialog.Trigger;
export const SheetClose = Dialog.Close;
export const SheetTitle = Dialog.Title;

/** Comes in from the right, over everything else. */
export function SheetContent({ className, children, ...props }: ComponentProps<typeof Dialog.Content>) {
  return (
    <Dialog.Portal>
      <Dialog.Overlay
        data-slot='sheet-overlay'
        className='fixed inset-0 z-30 bg-black/45 data-[state=closed]:animate-[appear_0.2s_ease-in_reverse_both] data-[state=open]:animate-[appear_0.25s_ease-out]'
      />
      <Dialog.Content
        data-slot='sheet-content'
        aria-describedby={undefined}
        className={cn(
          'fixed inset-y-0 right-0 z-30 flex w-full max-w-sm flex-col overflow-y-auto bg-background outline-none',
          'motion-safe:data-[state=closed]:animate-[slide_0.2s_ease-in_reverse_both] motion-safe:data-[state=open]:animate-[slide_0.35s_var(--ease-settle)]',
          className,
        )}
        {...props}
      >
        {children}
      </Dialog.Content>
    </Dialog.Portal>
  );
}
