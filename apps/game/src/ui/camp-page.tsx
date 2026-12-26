import { Check, Copy } from 'lucide-react';
import { useEffect, useState } from 'react';

import { inviteTo } from '@/camps';
import { Button } from '@/components/ui/button';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { CampDetails } from './camp-details';
import { SkySettings } from './camp-settings';
import { IslandPicker } from './island-picker';
import { KeptOutList } from './kept-out';
import { Rows, WideRow } from './rows';
import { Panels } from './settings';

/** How long it says so after copying, in ms. */
const COPIED = 2000;

/** The code of a camp, and an address that leads there. */
export function Invite({ code }: { code: string }) {
  const [copied, setCopied] = useState(false);
  useEffect(() => {
    if (!copied) return;
    const timer = setTimeout(() => setCopied(false), COPIED);
    return () => clearTimeout(timer);
  }, [copied]);

  return (
    <Rows>
      <WideRow label='Code' about='To join with it, or with the link in the invite.'>
        <div className='flex items-center justify-between gap-3'>
          <p className='font-display text-xl tracking-wider select-text'>{code}</p>
          <Button
            type='button'
            variant='outline'
            size='sm'
            className='min-w-32 font-bold'
            onClick={() =>
              navigator.clipboard.writeText(inviteTo(code)).then(
                () => setCopied(true),
                // Then there's still the code
                () => {},
              )
            }
          >
            {copied ? <Check /> : <Copy />}
            <span aria-live='polite'>{copied ? 'Copied' : 'Copy invite'}</span>
          </Button>
        </div>
      </WideRow>
    </Rows>
  );
}

/** About the camp the player is at. Its owner changes it here. */
export function CampPage({ session }: { session: Session }) {
  const camp = useStore((state) => state.camp);
  if (!camp) return null;
  const { about, mayChange } = camp;

  const sky = (
    <SkySettings sky={camp} now={() => session.now} patient onChange={(change) => session.changeSky(change)}>
      This is for everyone at the camp. A sky of your own is in Settings &gt; View.
    </SkySettings>
  );
  const invite = about.code && <Invite code={about.code} />;
  if (!mayChange) {
    return (
      <div className='grid gap-4'>
        {invite}
        <p>
          {about.code
            ? 'Bring your friends along with an invite. Only the owner can change this camp, or its time and weather.'
            : 'The big island belongs to everyone, so nobody can change it. To decide on the time, the weather and who can come, make a camp of your own in Menu > Other camps.'}
        </p>
      </div>
    );
  }
  // On a server without accounts, there's only the sky to change
  if (!about.code) return <Panels panels={[{ name: 'Time and weather', content: sky }]} />;
  return (
    <Panels
      panels={[
        {
          name: 'Camp',
          content: (
            <>
              {invite}
              <CampDetails details={about} onChange={(details) => session.changeDetails(details)} />
            </>
          ),
        },
        {
          name: 'Island',
          content: (
            <IslandPicker
              key={`${about.island} ${about.seed}`}
              picked={about}
              onChange={(picked) => session.changeDetails({ ...about, ...picked })}
            />
          ),
        },
        { name: 'Time and weather', content: sky },
        { name: 'Kept out', content: <KeptOutList /> },
      ]}
    />
  );
}
