import { Dices } from 'lucide-react';
import { useEffect, useRef, useState, type ReactElement, type RefObject } from 'react';

import { randomLook } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Dialog, DialogPanel, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { isForInterface } from '@/game/controls';
import type { Session } from '@/session';
import { setLook } from '@/store';

import { GraphicsSettings } from './graphics-settings';
import { LookEditor } from './look-editor';
import { useMenuSpace } from './menu-space';

const isWorld = (target: EventTarget | null) => target instanceof HTMLCanvasElement;

function Panel({ session, byKeyboard }: { session: Session; byKeyboard: RefObject<boolean> }) {
  const panel = useRef<HTMLDivElement>(null);
  const [tab, setTab] = useState('Character');
  useMenuSpace(panel, session);

  useEffect(() => {
    session.setPosing(tab === 'Character');
  }, [session, tab]);
  useEffect(() => () => session.setPosing(false), [session]);

  // Dragging the world turns the camera around the cat, and must not take the keys away from here
  useEffect(() => {
    const listeners = new AbortController();
    window.addEventListener('mousedown', (event) => isWorld(event.target) && event.preventDefault(), {
      signal: listeners.signal,
    });
    return () => listeners.abort();
  }, []);

  const tabs = [
    {
      name: 'Character',
      content: (
        <>
          <LookEditor />
          <Button variant='outline' className='mt-auto font-bold' onClick={() => setLook(randomLook())}>
            <Dices />
            Surprise me
          </Button>
        </>
      ),
    },
    { name: 'Graphics', content: <GraphicsSettings /> },
  ];

  return (
    <DialogPanel
      ref={panel}
      aria-describedby={undefined}
      // Arrows and letters are for the menu while it's open
      data-keys
      className='inset-x-3 bottom-3 max-h-[calc(100dvh-1.5rem)] p-4 md:inset-y-0 md:right-auto md:left-6 md:my-auto md:h-fit md:w-96 md:p-6'
      // On the menu itself: Tab goes on to what's in it
      onOpenAutoFocus={(event) => {
        event.preventDefault();
        panel.current?.focus();
      }}
      // Back to the button for those who use the keyboard, and to the game for everyone else
      onCloseAutoFocus={(event) => !byKeyboard.current && event.preventDefault()}
      onInteractOutside={(event) => isWorld(event.target) && event.preventDefault()}
    >
      <DialogTitle className='sr-only'>Menu</DialogTitle>
      <Tabs value={tab} onValueChange={setTab} className='gap-5'>
        <TabsList variant='line' className='h-8 gap-5 p-0'>
          {tabs.map(({ name }) => (
            <TabsTrigger key={name} value={name} className='flex-none px-0 font-display text-2xl font-normal'>
              {name}
            </TabsTrigger>
          ))}
        </TabsList>
        {/* All in one place, so the menu never changes size */}
        <div className='grid grid-cols-1'>
          {tabs.map(({ name, content }) => (
            <TabsContent
              key={name}
              value={name}
              forceMount
              className='col-start-1 row-start-1 flex min-w-0 flex-col gap-4 data-[state=inactive]:invisible'
            >
              {content}
            </TabsContent>
          ))}
        </div>
      </Tabs>
    </DialogPanel>
  );
}

interface Props {
  session: Session;
  /** Something else that Escape closes is open. */
  busy: boolean;
  open: boolean;
  onOpenChange: (open: boolean) => void;
  /** The button that opens it. */
  children: ReactElement;
}

/** The menu while playing, which Escape opens too. */
export function Menu({ session, busy, open, onOpenChange, children }: Props) {
  const byKeyboard = useRef(false);

  useEffect(() => {
    if (busy) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        // Whatever it has just closed has taken care of it
        if (event.code !== 'Escape' || event.repeat || event.defaultPrevented || isForInterface(event)) return;
        byKeyboard.current = false;
        onOpenChange(true);
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  }, [busy, onOpenChange]);

  return (
    // The world stays within reach, to look at the cat from all sides
    <Dialog modal={false} open={open} onOpenChange={onOpenChange}>
      <DialogTrigger
        asChild
        onClick={({ detail }) => {
          byKeyboard.current = detail === 0;
        }}
      >
        {children}
      </DialogTrigger>
      {open && <Panel session={session} byKeyboard={byKeyboard} />}
    </Dialog>
  );
}
