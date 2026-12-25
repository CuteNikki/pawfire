import { cn } from 'cn';
import { XIcon } from 'lucide-react';
import { Dialog as DialogPrimitive } from 'radix-ui';
import * as React from 'react';

function Dialog(props: React.ComponentProps<typeof DialogPrimitive.Root>) {
  return <DialogPrimitive.Root data-slot='dialog' {...props} />;
}

function DialogTrigger(props: React.ComponentProps<typeof DialogPrimitive.Trigger>) {
  return <DialogPrimitive.Trigger data-slot='dialog-trigger' {...props} />;
}

/** Goes where its classes put it, without anything over the rest of the page. */
function DialogPanel({
  className,
  children,
  showCloseButton = true,
  ...props
}: React.ComponentProps<typeof DialogPrimitive.Content> & { showCloseButton?: boolean }) {
  return (
    <DialogPrimitive.Portal>
      <DialogPrimitive.Content
        data-slot='dialog-content'
        // A controller goes through what's in here
        data-pad=''
        className={cn(
          // What's in it goes by its width, not by the screen's
          '@container fixed z-50 grid scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto rounded-xl border bg-card text-card-foreground shadow-xl outline-none data-open:animate-pop',
          className,
        )}
        {...props}
      >
        {children}
        {showCloseButton && (
          <DialogPrimitive.Close
            data-slot='dialog-close'
            className='absolute top-4 right-4 flex size-8 cursor-pointer items-center justify-center rounded-full text-muted-foreground transition-colors hover:bg-accent hover:text-foreground focus-visible:outline-3 focus-visible:outline-ring'
          >
            <XIcon className='size-4' />
            <span className='sr-only'>Close</span>
          </DialogPrimitive.Close>
        )}
      </DialogPrimitive.Content>
    </DialogPrimitive.Portal>
  );
}

/** In the middle, over a darker page. */
function DialogContent({ className, ...props }: React.ComponentProps<typeof DialogPanel>) {
  return (
    <>
      <DialogPrimitive.Portal>
        <DialogPrimitive.Overlay data-slot='dialog-overlay' className='fixed inset-0 z-50 bg-black/15' />
      </DialogPrimitive.Portal>
      <DialogPanel
        className={cn(
          'top-1/2 left-1/2 max-h-[calc(100dvh-2rem)] w-full max-w-[calc(100%-2rem)] -translate-1/2 gap-5 p-6 sm:max-w-sm',
          className,
        )}
        {...props}
      />
    </>
  );
}

function DialogTitle({ className, ...props }: React.ComponentProps<typeof DialogPrimitive.Title>) {
  return (
    <DialogPrimitive.Title
      data-slot='dialog-title'
      className={cn('text-lg leading-none font-semibold', className)}
      {...props}
    />
  );
}

export { Dialog, DialogContent, DialogPanel, DialogTitle, DialogTrigger };
