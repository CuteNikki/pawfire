import { Settings } from 'lucide-react';
import { useId, useRef } from 'react';

import { cleanText, MAX_NAME_LENGTH } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import type { Session } from '@/session';
import { setName, useStore } from '@/store';

import { LookEditor } from './look-editor';
import { useMenuSpace } from './menu-space';
import { Presets } from './presets';
import { RoundButton } from './round-button';
import { SettingsDialog } from './settings-dialog';
import { SurpriseButton } from './surprise-button';

export function JoinCard({ session }: { session: Session | null }) {
  const name = useStore((state) => state.name);
  const joining = useStore((state) => state.phase === 'joining');
  const unsupported = useStore((state) => state.unsupported);
  const error = useStore((state) => state.error);
  const nameField = useId();
  const card = useRef<HTMLDivElement>(null);
  const ready = !joining && !unsupported && cleanText(name, MAX_NAME_LENGTH) !== '';
  const message = unsupported ? 'This browser has no WebGL, which the game needs. Is hardware acceleration on?' : error;

  useMenuSpace(card, session);

  return (
    <>
      <div className='pointer-events-none absolute inset-0 flex overflow-y-auto p-3 md:p-6 md:pl-[8vw]'>
        <Card
          ref={card}
          className='pointer-events-auto mx-auto mt-auto w-full max-w-sm gap-4 py-4 shadow-xl max-md:max-h-[70dvh] md:mx-0 md:my-auto md:py-6'
        >
          <CardHeader className='px-4 max-md:sr-only md:px-6'>
            <CardTitle>
              <h1 className='font-display text-3xl'>Campfire</h1>
            </CardTitle>
          </CardHeader>
          <CardContent className='flex min-h-0 flex-col px-4 md:px-6'>
            <form
              className='flex min-h-0 flex-col gap-4'
              onSubmit={(event) => {
                event.preventDefault();
                if (ready) session?.join();
              }}
            >
              <div className='grid gap-2'>
                <label htmlFor={nameField} className='text-sm leading-normal font-bold'>
                  Name
                </label>
                <Input
                  id={nameField}
                  value={name}
                  maxLength={MAX_NAME_LENGTH}
                  placeholder='Your name'
                  autoComplete='off'
                  spellCheck={false}
                  onChange={(event) => setName(event.target.value)}
                />
              </div>
              <LookEditor />
              <div className='grid gap-2'>
                <div className='grid grid-cols-2 gap-2'>
                  <Presets />
                  <SurpriseButton />
                </div>
                <Button size='lg' className='font-bold' disabled={!ready}>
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
      {/* Where the menu is while playing */}
      <div className='pointer-events-none absolute top-0 right-0 p-3 sm:p-4'>
        <SettingsDialog>
          <RoundButton label='Settings'>
            <Settings />
          </RoundButton>
        </SettingsDialog>
      </div>
    </>
  );
}
