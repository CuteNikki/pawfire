import { Settings } from 'lucide-react';
import { useId, useRef } from 'react';

import { cleanText, MAX_NAME_LENGTH } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import type { Session } from '@/session';
import { setName, useStore } from '@/store';

import { AccountPanel, PersonPicture } from './account';
import { CornerDialog } from './corner-dialog';
import { Logo } from './logo';
import { LookEditor } from './look-editor';
import { useMenuSpace } from './menu-space';
import { Presets } from './presets';
import { RoundButton } from './round-button';
import { SETTINGS_SIZE, SettingsTabs } from './settings';
import { SurpriseButton } from './surprise-button';

/** Only there once it's known who plays, and not on a server without accounts. */
function Account() {
  const account = useStore((state) => state.account);
  const failed = useStore((state) => state.signInFailed);
  if (!account && !failed) return null;
  const label = account === 'signed-in' ? 'Account' : 'Sign in';
  return (
    <CornerDialog
      title={label}
      defaultOpen={failed}
      button={
        <RoundButton
          label={label}
          className='pointer-events-auto rounded-full bg-card font-bold shadow-md md:w-auto md:px-4'
        >
          <PersonPicture className='[img&]:size-5 [svg&]:size-4' />
          <span className='max-md:sr-only'>{label}</span>
        </RoundButton>
      }
    >
      <AccountPanel />
    </CornerDialog>
  );
}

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
    <div data-pad='look' className='contents'>
      <div className='pointer-events-none absolute inset-0 flex overflow-y-auto screen-edges md:p-6 md:pl-[max(8vw,env(safe-area-inset-left))]'>
        <Card
          ref={card}
          className='pointer-events-auto mx-auto mt-auto max-h-[70dvh] w-full max-w-sm gap-4 py-4 shadow-xl md:mx-0 md:my-auto md:max-h-[calc(100dvh-3rem)] md:py-6'
        >
          <CardHeader className='px-4 max-md:sr-only md:px-6'>
            <CardTitle>
              <h1>
                <Logo className='mx-auto h-14' />
              </h1>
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
                <Button type='submit' size='lg' className='font-bold' disabled={!ready}>
                  {joining ? 'Joining...' : 'Join the camp'}
                </Button>
              </div>
              {message && (
                <p role='alert' className='text-sm font-semibold text-destructive'>
                  {message}
                </p>
              )}
            </form>
          </CardContent>
        </Card>
      </div>
      {/* The card has no room for it on a phone */}
      <div aria-hidden className='pointer-events-none absolute top-0 left-0 screen-edges md:hidden'>
        <Logo className='h-8' />
      </div>
      {/* Where the menu is while playing */}
      <div className='pointer-events-none absolute top-0 right-0 flex gap-2 screen-edges'>
        <Account />
        <CornerDialog
          title='Settings'
          className={SETTINGS_SIZE}
          button={
            <RoundButton label='Settings'>
              <Settings />
            </RoundButton>
          }
        >
          <SettingsTabs />
        </CornerDialog>
      </div>
    </div>
  );
}
