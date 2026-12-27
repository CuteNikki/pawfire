import { cn } from 'cn';
import { User } from 'lucide-react';
import { useState } from 'react';

import { deleteAccount, signIn, signOut } from '@/account';
import { Button } from '@/components/ui/button';
import { useStore } from '@/store';
import { privacyPage, termsPage } from '@/website';

function DiscordIcon() {
  return (
    <svg viewBox='0 0 24 24' fill='currentColor' aria-hidden>
      <path d='M20.317 4.3698a19.7913 19.7913 0 00-4.8851-1.5152.0741.0741 0 00-.0785.0371c-.211.3753-.4447.8648-.6083 1.2495-1.8447-.2762-3.68-.2762-5.4868 0-.1636-.3933-.4058-.8742-.6177-1.2495a.077.077 0 00-.0785-.037 19.7363 19.7363 0 00-4.8852 1.515.0699.0699 0 00-.0321.0277C.5334 9.0458-.319 13.5799.0992 18.0578a.0824.0824 0 00.0312.0561c2.0528 1.5076 4.0413 2.4228 5.9929 3.0294a.0777.0777 0 00.0842-.0276c.4616-.6304.8731-1.2952 1.226-1.9942a.076.076 0 00-.0416-.1057c-.6528-.2476-1.2743-.5495-1.8722-.8923a.077.077 0 01-.0076-.1277c.1258-.0943.2517-.1923.3718-.2914a.0743.0743 0 01.0776-.0105c3.9278 1.7933 8.18 1.7933 12.0614 0a.0739.0739 0 01.0785.0095c.1202.099.246.1981.3728.2924a.077.077 0 01-.0066.1276 12.2986 12.2986 0 01-1.873.8914.0766.0766 0 00-.0407.1067c.3604.698.7719 1.3628 1.225 1.9932a.076.076 0 00.0842.0286c1.961-.6067 3.9495-1.5219 6.0023-3.0294a.077.077 0 00.0313-.0552c.5004-5.177-.8382-9.6739-3.5485-13.6604a.061.061 0 00-.0312-.0286zM8.02 15.3312c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9555-2.4189 2.157-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.9555 2.4189-2.1569 2.4189zm7.9748 0c-1.1825 0-2.1569-1.0857-2.1569-2.419 0-1.3332.9554-2.4189 2.1569-2.4189 1.2108 0 2.1757 1.0952 2.1568 2.419 0 1.3332-.946 2.4189-2.1568 2.4189Z' />
    </svg>
  );
}

/** The player's picture at Discord, or a sign for one. */
export function PersonPicture({ className }: { className?: string }) {
  const picture = useStore((state) => state.person?.picture);
  /** One that's gone, as they have a new one at Discord by now. */
  const [gone, setGone] = useState<string>();
  if (!picture || picture === gone) return <User className={className} />;
  return (
    <img
      src={picture}
      alt=''
      referrerPolicy='no-referrer'
      draggable={false}
      className={cn('rounded-full object-cover', className)}
      onError={() => setGone(picture)}
    />
  );
}

/** What signing in means, wherever that's possible. */
function Terms() {
  if (!termsPage || !privacyPage) return null;
  const link = 'underline underline-offset-2 transition-colors hover:text-foreground';
  return (
    <p className='text-sm text-muted-foreground'>
      By signing in, you agree to our{' '}
      <a href={termsPage} target='_blank' rel='noreferrer' className={link}>
        terms
      </a>{' '}
      and{' '}
      <a href={privacyPage} target='_blank' rel='noreferrer' className={link}>
        privacy policy
      </a>
      . Voice chat is recorded for reports.
    </p>
  );
}

function Guest({ failed }: { failed: boolean }) {
  return (
    <>
      <p>Sign in to save your characters and catches, and to have them on all your devices.</p>
      <Button type='button' size='lg' className='font-bold' onClick={signIn}>
        <DiscordIcon />
        Continue with Discord
      </Button>
      {failed && (
        <p role='alert' className='text-sm font-semibold text-destructive'>
          Signing in didn't work. Please try again.
        </p>
      )}
      <p className='text-sm text-muted-foreground'>
        Of your Discord account, only the ID, name and picture are saved. Pawfire can't see your email address, your
        messages or your servers.
      </p>
      <Terms />
    </>
  );
}

export const DELETE_QUESTION =
  'Delete your account? Your camp and your friends are gone then. Your characters and catches stay in this browser, but are gone from all other devices.';

function SignedIn() {
  const name = useStore((state) => state.person?.name);
  const [deleting, setDeleting] = useState(false);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  async function run(action: () => Promise<boolean>) {
    setBusy(true);
    setFailed(false);
    const worked = await action();
    setBusy(false);
    setFailed(!worked);
  }

  return (
    <>
      {deleting ? (
        <>
          <p>{DELETE_QUESTION}</p>
          {/* Not where the button before was, for those who click twice */}
          <div className='grid grid-cols-2 gap-2'>
            <Button
              type='button'
              variant='destructive'
              size='lg'
              className='font-bold'
              disabled={busy}
              onClick={() => void run(deleteAccount)}
            >
              Delete
            </Button>
            <Button
              type='button'
              variant='outline'
              size='lg'
              className='font-bold'
              disabled={busy}
              onClick={() => setDeleting(false)}
            >
              Cancel
            </Button>
          </div>
        </>
      ) : (
        <>
          <div className='flex items-center gap-3'>
            <div className='grid size-11 shrink-0 place-items-center rounded-full bg-accent'>
              <PersonPicture className='[img&]:size-full [svg&]:size-5' />
            </div>
            <div className='min-w-0 leading-snug'>
              {name && <p className='truncate font-bold'>{name}</p>}
              <p className={cn(name && 'text-sm text-muted-foreground')}>Signed in with Discord</p>
            </div>
          </div>
          <p>Your name, characters and catches are saved, and come with you to all your devices.</p>
          <div className='grid grid-cols-2 gap-2'>
            <Button
              type='button'
              variant='outline'
              size='lg'
              className='font-bold'
              disabled={busy}
              onClick={() => void run(signOut)}
            >
              Sign out
            </Button>
            <Button
              type='button'
              variant='destructive'
              size='lg'
              className='font-bold'
              disabled={busy}
              onClick={() => setDeleting(true)}
            >
              Delete account
            </Button>
          </div>
        </>
      )}
      {failed && (
        <p role='alert' className='text-sm font-semibold text-destructive'>
          That didn't work. Check your connection and try again.
        </p>
      )}
    </>
  );
}

/** For what only works with an account. */
export function SignInFirst({ children }: { children: string }) {
  return (
    <div className='grid gap-4'>
      <p>{children}</p>
      <Button type='button' size='lg' className='font-bold' onClick={signIn}>
        <DiscordIcon />
        Continue with Discord
      </Button>
      <Terms />
    </div>
  );
}

/** Signing in and out. */
export function AccountPanel() {
  const signedIn = useStore((state) => state.account === 'signed-in');
  const failed = useStore((state) => state.signInFailed);
  // A long name is cut off instead of making it wider
  return <div className='grid min-w-0 grid-cols-1 gap-4'>{signedIn ? <SignedIn /> : <Guest failed={failed} />}</div>;
}
