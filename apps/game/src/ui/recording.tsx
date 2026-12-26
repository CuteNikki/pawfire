import { useState } from 'react';

import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogTitle } from '@/components/ui/dialog';
import { FAILED } from '@/friends';
import { useCursor } from '@/mouse';
import { agreeToRecording, privacyPage } from '@/recording';
import { useStore } from '@/store';

import { Problem } from './camps';

/** Asks whether the player agrees to being recorded, which it takes to talk. Nothing is until then. */
export function RecordingDialog() {
  const open = useStore((state) => state.asksRecording);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);
  useCursor(open);

  const close = () => {
    setFailed(false);
    useStore.setState({ asksRecording: false });
  };
  const say = async (agrees: boolean) => {
    setBusy(true);
    const worked = await agreeToRecording(agrees);
    setBusy(false);
    if (worked) close();
    else setFailed(true);
  };

  return (
    <Dialog open={open} onOpenChange={(open) => !open && close()}>
      <DialogContent
        aria-describedby={undefined}
        data-keys
        className='sm:max-w-md'
        // Nobody should agree by pressing Space for something else
        onOpenAutoFocus={(event) => {
          event.preventDefault();
          (event.currentTarget as HTMLElement | null)?.focus();
        }}
        onCloseAutoFocus={(event) => event.preventDefault()}
      >
        <DialogTitle className='pr-8 font-display text-2xl leading-normal font-normal'>Voice chat</DialogTitle>
        <div className='grid gap-3'>
          <p className='font-bold'>To talk to others, you have to agree to being recorded.</p>
          <ul className='grid list-disc gap-2 pl-5 text-sm'>
            <li>
              The server remembers the last 60 seconds of what you say in the voice chat, at camps and in parties.
              Everything older is deleted right away.
            </li>
            <li>
              Only if someone reports you for what you say, the 60 seconds before and after that are kept, for the
              moderators to listen to. They&apos;re deleted once a moderator is done with the report, and after 14 days
              at the latest.
            </li>
            <li>To check such a report, a moderator can also listen at your camp without you seeing them.</li>
          </ul>
          <p className='text-sm text-muted-foreground'>
            You can change your mind at any time under Settings &gt; Privacy. If you&apos;re younger than 16, ask your
            parents first.
            {privacyPage && (
              <>
                {' '}
                <a href={privacyPage} target='_blank' rel='noreferrer' className='underline underline-offset-2'>
                  More about your privacy
                </a>
              </>
            )}
          </p>
        </div>
        <Problem>{failed ? FAILED : null}</Problem>
        <div className='grid grid-cols-2 gap-2 *:font-bold'>
          <Button type='button' variant='outline' disabled={busy} onClick={() => void say(false)}>
            Only listen
          </Button>
          <Button type='button' variant='outline' disabled={busy} onClick={() => void say(true)}>
            I agree
          </Button>
        </div>
      </DialogContent>
    </Dialog>
  );
}
