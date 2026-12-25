import { useRef, type ReactElement, type ReactNode } from 'react';

import { Dialog, DialogContent, DialogTitle, DialogTrigger } from '@/components/ui/dialog';

interface Props {
  title: string;
  /** The button in the corner that opens it. */
  button: ReactElement;
  defaultOpen?: boolean;
  /** For those who open and close it themselves. */
  open?: boolean;
  onOpenChange?: (open: boolean) => void;
  className?: string;
  children: ReactNode;
}

/** What the menu has while playing, for before joining, when the character is right there already. */
export function CornerDialog({ title, button, defaultOpen = false, open, onOpenChange, className, children }: Props) {
  const clicked = useRef(false);

  return (
    <Dialog {...(open === undefined ? { defaultOpen } : { open })} {...(onOpenChange && { onOpenChange })}>
      <DialogTrigger asChild onClick={({ detail }) => (clicked.current = detail > 0)}>
        {button}
      </DialogTrigger>
      <DialogContent
        className={className}
        aria-describedby={undefined}
        // Arrows and letters are for the dialog while it's open
        data-keys
        // Back to the button for those who use the keyboard, and to the game for everyone else
        onCloseAutoFocus={(event) => clicked.current && event.preventDefault()}
      >
        <DialogTitle className='font-display text-2xl font-normal'>{title}</DialogTitle>
        {children}
      </DialogContent>
    </Dialog>
  );
}
