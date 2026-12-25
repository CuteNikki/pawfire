import { cn } from 'cn';
import { ArrowLeft, Tent, Users } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';

import {
  changeSky,
  cleanText,
  CODE_LENGTH,
  MAX_CAMP_NAME_LENGTH,
  MAX_PLAYERS,
  openSky,
  parseCode,
  type CampListing,
  type CampsAnswer,
  type CampDetails as Details,
  type SkyChange,
} from '@campfire/shared';
import { signIn } from '@/account';
import { listCamps, makeCamp, NO_SUCH_CAMP, type Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogTitle, DialogTrigger } from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { CampDetails, TAG_NAMES } from './camp-details';
import { SkySettings } from './camp-settings';
import { Panels, Scrolling, SETTINGS_SIZE } from './settings';

/** How wide the list of camps is. */
export const CAMPS_SIZE = 'flex flex-col sm:max-w-md';

/** How often the list is read again, in ms. */
const REFRESH = 5000;

/** On the way to a camp, whether it's from another one or not. */
export const useBusy = () => useStore(({ phase, moving }) => moving || phase === 'joining');

const targetOf = ({ code, name }: CampListing): Target | null => (code === null ? null : { code, name });

/** What went wrong, if anything did. */
export function Problem({ children }: { children: string | null }) {
  return (
    children && (
      <p role='alert' className='text-sm font-semibold text-destructive'>
        {children}
      </p>
    )
  );
}

function CampRow({ camp, isMine = false, onJoin }: { camp: CampListing; isMine?: boolean; onJoin: () => void }) {
  const busy = useBusy();
  const isGuest = useStore((state) => state.account === 'guest');
  const isHere = useStore((state) => state.camp?.about.code === camp.code);
  const about = [
    isHere && "You're here",
    !camp.isPublic && 'With an invite',
    camp.accountsOnly && 'Account needed',
    ...camp.tags.map((tag) => TAG_NAMES[tag]),
  ].filter(Boolean);
  // There's always room for its owner
  const isFull = !isMine && camp.players >= camp.size;
  return (
    <Button
      type='button'
      variant='outline'
      className={cn('h-14 w-full justify-between gap-4 px-4 text-left', isHere && 'bg-muted disabled:opacity-100')}
      disabled={busy || isHere || isFull || (camp.accountsOnly && isGuest)}
      onClick={onJoin}
    >
      <span className='min-w-0 leading-snug'>
        <span className='block truncate text-base font-bold'>{camp.name}</span>
        {about.length > 0 && (
          <span className='block truncate text-sm font-normal text-muted-foreground'>{about.join(', ')}</span>
        )}
      </span>
      <span className='flex items-center gap-2 font-bold tabular-nums'>
        <Users aria-hidden />
        <span className='sr-only'>Players:</span>
        {isFull && !isHere ? 'Full' : `${camp.players} / ${camp.size}`}
      </span>
    </Button>
  );
}

function CodeField({ onJoin }: { onJoin: (target: Target) => void }) {
  const id = useId();
  const busy = useBusy();
  const [typed, setTyped] = useState('');
  const [wrong, setWrong] = useState(false);
  return (
    <form
      className='grid gap-2'
      onSubmit={(event) => {
        event.preventDefault();
        // This is within the form for joining the last camp, as far as events go
        event.stopPropagation();
        const code = parseCode(typed);
        setWrong(!code);
        if (code) onJoin({ code, name: null });
      }}
    >
      <label htmlFor={id} className='text-sm leading-normal font-bold'>
        Join with a code
      </label>
      <div className='flex gap-2'>
        <Input
          id={id}
          value={typed}
          // With room for spaces, as it may be pasted with some
          maxLength={CODE_LENGTH * 2}
          placeholder='Code'
          autoComplete='off'
          autoCapitalize='characters'
          spellCheck={false}
          className='uppercase placeholder:normal-case'
          onChange={({ target }) => {
            setTyped(target.value);
            setWrong(false);
          }}
        />
        <Button type='submit' variant='outline' className='font-bold' disabled={busy || !typed.trim()}>
          Join
        </Button>
      </div>
      <Problem>{wrong ? NO_SUCH_CAMP : null}</Problem>
    </form>
  );
}

/** The camps to go to, with one's own on top. */
export function CampList({ onJoin, onNew }: { onJoin: (target: Target | null) => void; onNew: () => void }) {
  const account = useStore((state) => state.account);
  const error = useStore((state) => state.error);
  const [answer, setAnswer] = useState<CampsAnswer | null>(null);
  const [unreachable, setUnreachable] = useState(false);

  useEffect(() => {
    let closed = false;
    const read = async () => {
      const next = await listCamps();
      if (closed) return;
      setUnreachable(next === 'unreachable');
      if (next !== 'unreachable') setAnswer(next);
    };
    void read();
    const timer = setInterval(() => void read(), REFRESH);
    return () => {
      closed = true;
      clearInterval(timer);
    };
  }, []);

  const mine = answer?.mine;
  const open = answer?.camps.filter(({ code }) => code === null || code !== mine?.code);
  return (
    <Scrolling>
      <div className='grid min-w-0 content-start gap-5'>
        <Problem>{error ?? (unreachable ? "Can't reach the camps. Check your connection." : null)}</Problem>
        {account && (
          <section className='grid gap-2'>
            <h3 className='text-sm font-bold'>Your camp</h3>
            {account === 'guest' ? (
              <Button type='button' variant='outline' className='h-14 font-bold' onClick={signIn}>
                Sign in to make your own
              </Button>
            ) : mine ? (
              <CampRow camp={mine} isMine onJoin={() => onJoin(targetOf(mine))} />
            ) : (
              <Button type='button' variant='outline' className='h-14 font-bold' disabled={!answer} onClick={onNew}>
                <Tent />
                Make your own camp
              </Button>
            )}
          </section>
        )}
        <section className='grid gap-2'>
          <h3 className='text-sm font-bold'>Open camps</h3>
          {open ? (
            open.map((camp) => <CampRow key={camp.code} camp={camp} onJoin={() => onJoin(targetOf(camp))} />)
          ) : (
            <div className='h-14 animate-pulse rounded-md bg-muted' />
          )}
        </section>
        <CodeField onJoin={onJoin} />
      </div>
    </Scrolling>
  );
}

/** Everything about a camp is decided before it's made, and can be changed there later. */
export function NewCamp({ onMade }: { onMade: (target: Target | null) => void }) {
  const owner = useStore((state) => state.name);
  const error = useStore((state) => state.error);
  const joining = useBusy();
  const [details, setDetails] = useState<Details>(() => ({
    name: cleanText(`${cleanText(owner, MAX_CAMP_NAME_LENGTH - "'s camp".length)}'s camp`, MAX_CAMP_NAME_LENGTH),
    isPublic: false,
    accountsOnly: false,
    size: MAX_PLAYERS,
    tags: [],
  }));
  /** Shown as it will be, and made by the server from the same changes. */
  const [sky, setSky] = useState(() => openSky(performance.now(), new Date()));
  const [changes, setChanges] = useState<SkyChange[]>([]);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);
  const latest = useRef(details);

  const make = async () => {
    setBusy(true);
    setFailed(false);
    const camp = await makeCamp(latest.current, changes);
    setBusy(false);
    setFailed(!camp);
    if (camp) onMade(targetOf(camp));
  };

  return (
    <>
      <Panels
        panels={[
          {
            name: 'Camp',
            content: (
              <CampDetails
                details={details}
                onChange={(next) => {
                  latest.current = next;
                  setDetails(next);
                }}
              />
            ),
          },
          {
            name: 'Time and weather',
            content: (
              <SkySettings
                sky={sky}
                now={() => performance.now()}
                onChange={(change) => {
                  setSky((before) => changeSky(before, change, performance.now(), new Date()));
                  setChanges((before) => [...before, change]);
                }}
              >
                How it is when you open the camp. You can change it there at any time.
              </SkySettings>
            ),
          },
        ]}
      />
      <Problem>{failed ? "That didn't work. Check your connection and try again." : error}</Problem>
      <Button
        type='button'
        size='lg'
        className='shrink-0 font-bold'
        disabled={busy || joining}
        onClick={() => void make()}
      >
        Make camp and join
      </Button>
    </>
  );
}

interface Props {
  session: Session | null;
  disabled: boolean;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

/** Where to pick a camp before playing, or to make one. */
export function Camps({ session, disabled, open, onOpenChange }: Props) {
  const [page, setPage] = useState<'list' | 'new'>('list');
  const join = (target: Target | null) => session?.join(target);

  return (
    <Dialog
      open={open}
      onOpenChange={(next) => {
        onOpenChange(next);
        setPage('list');
        useStore.setState({ error: null });
      }}
    >
      <DialogTrigger asChild>
        <Button type='button' variant='outline' size='lg' className='font-bold' disabled={disabled}>
          <Tent />
          Camps
        </Button>
      </DialogTrigger>
      <DialogContent
        key={page}
        aria-describedby={undefined}
        data-keys
        className={page === 'new' ? SETTINGS_SIZE : CAMPS_SIZE}
        onEscapeKeyDown={(event) => {
          if (page === 'list') return;
          event.preventDefault();
          setPage('list');
        }}
      >
        <div className='flex items-center gap-2'>
          {page === 'new' && (
            <Button
              type='button'
              variant='ghost'
              size='icon-sm'
              className='-ml-1.5 rounded-full'
              aria-label='Back'
              title='Back'
              onClick={() => setPage('list')}
            >
              <ArrowLeft />
            </Button>
          )}
          <DialogTitle className='font-display text-2xl font-normal'>
            {page === 'new' ? 'Your camp' : 'Camps'}
          </DialogTitle>
        </div>
        {page === 'new' ? <NewCamp onMade={join} /> : <CampList onJoin={join} onNew={() => setPage('new')} />}
      </DialogContent>
    </Dialog>
  );
}
