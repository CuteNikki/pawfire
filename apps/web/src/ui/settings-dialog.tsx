import { useRef, type ReactElement } from 'react';

import { Dialog, DialogContent, DialogTitle, DialogTrigger } from '@/components/ui/dialog';

import { GraphicsSettings } from './graphics-settings';

/** The settings before joining, when the character is right there already. */
export function SettingsDialog({ children }: { children: ReactElement }) {
  const clicked = useRef(false);

  return (
    <Dialog>
      <DialogTrigger asChild onClick={({ detail }) => (clicked.current = detail > 0)}>
        {children}
      </DialogTrigger>
      <DialogContent
        aria-describedby={undefined}
        // Arrows and letters are for the dialog while it's open
        data-keys
        // Back to the button for those who use the keyboard, and to the game for everyone else
        onCloseAutoFocus={(event) => clicked.current && event.preventDefault()}
      >
        <DialogTitle className='font-display text-2xl font-normal'>Graphics</DialogTitle>
        <GraphicsSettings />
      </DialogContent>
    </Dialog>
  );
}
