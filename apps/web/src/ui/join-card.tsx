import { Dices, Settings } from 'lucide-react';
import { useEffect, useRef } from 'react';

import { cleanText, MAX_NAME_LENGTH, randomLook } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import type { Session } from '@/session';
import { setLook, setName, useStore } from '@/store';

import { LookEditor } from './look-editor';
import { SettingsDialog } from './settings-dialog';

/** From this share of the screen's width on, the card is at the bottom instead of next to the cat. */
const FULL_WIDTH = 0.6;

export function JoinCard({ session }: { session: Session | null }) {
  const name = useStore((state) => state.name);
  const joining = useStore((state) => state.phase === 'joining');
  const unsupported = useStore((state) => state.unsupported);
  const error = useStore((state) => state.error);
  const card = useRef<HTMLDivElement>(null);
  const ready = !joining && !unsupported && cleanText(name, MAX_NAME_LENGTH) !== '';
  const message = unsupported ? 'This browser has no WebGL, which the game needs. Is hardware acceleration on?' : error;

  // The cat stands in the space the card leaves free
  useEffect(() => {
    const element = card.current;
    if (!element || !session) return;
    const measure = () => {
      const { left, right, top } = element.getBoundingClientRect();
      const beside = right - left < window.innerWidth * FULL_WIDTH;
      session.setMenuSize(beside ? right : 0, beside ? 0 : window.innerHeight - top);
    };
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    observer.observe(document.body);
    return () => observer.disconnect();
  }, [session]);

  return (
    <div className='pointer-events-none absolute inset-0 flex overflow-y-auto p-3 md:p-6 md:pl-[8vw]'>
      <Card
        ref={card}
        className='pointer-events-auto mx-auto mt-auto w-full max-w-sm gap-4 py-4 shadow-xl md:mx-0 md:my-auto md:py-6'
      >
        <CardHeader className='px-4 max-md:sr-only md:px-6'>
          <CardTitle>
            <h1 className='font-display text-3xl'>Campfire</h1>
          </CardTitle>
        </CardHeader>
        <CardContent className='px-4 md:px-6'>
          <form
            className='flex flex-col gap-4'
            onSubmit={(event) => {
              event.preventDefault();
              if (ready) session?.join();
            }}
          >
            <Input
              value={name}
              maxLength={MAX_NAME_LENGTH}
              aria-label='Name'
              placeholder='Your name'
              autoComplete='off'
              spellCheck={false}
              onChange={(event) => setName(event.target.value)}
            />
            <LookEditor />
            <div className='flex gap-2'>
              <Button
                type='button'
                variant='outline'
                size='icon-lg'
                aria-label='Surprise me'
                title='Surprise me'
                onClick={() => setLook(randomLook())}
              >
                <Dices />
              </Button>
              <SettingsDialog>
                <Button type='button' variant='outline' size='icon-lg' aria-label='Settings' title='Settings'>
                  <Settings />
                </Button>
              </SettingsDialog>
              <Button size='lg' className='flex-1 font-bold' disabled={!ready}>
                {joining ? 'Joining...' : 'Join the camp'}
              </Button>
            </div>
            {message && (
              <p role='alert' className='text-sm font-semibold text-destructive'>
                {message}
              </p>
            )}
            <p className='hidden text-sm text-muted-foreground pointer-coarse:block'>
              You need a keyboard to walk around for now.
            </p>
          </form>
        </CardContent>
      </Card>
    </div>
  );
}
