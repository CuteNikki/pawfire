import { cn } from 'cn';
import { Map as MapIcon, Mic, MicOff, Tent, TreePalm, Users } from 'lucide-react';
import { useEffect, useId, useRef, useState } from 'react';

import {
  changeSky,
  cleanText,
  CODE_LENGTH,
  isHub,
  landOf,
  MAX_CAMP_NAME_LENGTH,
  newSeed,
  openSky,
  parseCode,
  USUAL_PLAYERS,
  type CampListing,
  type CampsAnswer,
  type CampDetails as Details,
  type SkyChange,
} from '@campfire/shared';
import { ISLAND_NAMES, TAG_NAMES } from '@/camp-words';
import { listCamps, makeCamp, NO_SUCH_CAMP, type Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { isInMenu, useStore } from '@/store';

import { CampDetails } from './camp-details';
import { SkySettings } from './camp-settings';
import { IslandMap } from './island-map';
import { IslandPicker } from './island-picker';
import { Panels, Scrolling } from './panels';

/** How wide the list of camps is. */
export const CAMPS_SIZE = 'flex flex-col sm:max-w-md';

/** How often the list is read again, in ms. */
const REFRESH = 5000;

/** On the way to a camp, whether it's from another one or not. */
export const useBusy = () => useStore(({ phase, moving }) => moving || phase === 'joining');

/** What went wrong since this shows, in the menu that the game opens with, where the chat is behind it on phones. */
export function useWrong() {
  const [since] = useState(() => useStore.getState().chat.at(-1)?.key ?? -1);
  return useStore((state) => {
    const last = state.chat.at(-1);
    if (!isInMenu(state) || !last || last.key <= since || last.tone !== 'error') return null;
    return last.parts.map(({ text }) => text).join('');
  });
}

export const targetOf = ({ code, name }: CampListing): Target | null => (code === null ? null : { code, name });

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

/** What someone's island looks like, before going there. */
function Peek({ camp }: { camp: CampListing }) {
  return (
    <Popover>
      <PopoverTrigger asChild>
        <Button
          type='button'
          variant='outline'
          size='icon'
          className='h-auto'
          aria-label={`Map of ${camp.name}`}
          title='Look at the map'
        >
          <MapIcon />
        </Button>
      </PopoverTrigger>
      <PopoverContent
        align='end'
        collisionPadding={8}
        // As large as there's room for, on a phone on its side
        className='w-[min(--spacing(72),var(--radix-popover-content-available-height))] p-2'
      >
        <IslandMap island={landOf(camp)} className='w-full' />
      </PopoverContent>
    </Popover>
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
    isHub(camp) && 'For everyone',
    ...camp.tags.map((tag) => TAG_NAMES[tag]),
  ].filter(Boolean);
  // There's always room for its owner
  const isFull = !isMine && camp.players >= camp.size;
  const Voice = camp.voice ? Mic : MicOff;
  return (
    <div className='flex gap-2'>
      <Button
        type='button'
        variant='outline'
        className={cn(
          'grid h-auto min-w-0 flex-1 grid-cols-1 gap-1 px-3 py-2 text-left',
          isHere && 'bg-muted disabled:opacity-100',
        )}
        disabled={busy || isHere || isFull || (camp.accountsOnly && isGuest)}
        onClick={onJoin}
      >
        <span className='flex items-center justify-between gap-4'>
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
        </span>
        <span className='flex flex-wrap gap-x-3 text-sm font-normal text-muted-foreground'>
          <span className='flex items-center gap-1'>
            <Voice aria-hidden />
            {camp.voice ? 'Voice chat' : 'No voice chat'}
          </span>
          <span className='flex items-center gap-1'>
            <TreePalm aria-hidden />
            {ISLAND_NAMES[camp.island]} island
          </span>
        </span>
      </Button>
      <Peek camp={camp} />
    </div>
  );
}

function CodeField({ onJoin }: { onJoin: (target: Target) => void }) {
  const id = useId();
  const busy = useBusy();
  const [typed, setTyped] = useState('');
  const [wrong, setWrong] = useState(false);
  return (
    <form
      className='grid grid-cols-1 gap-2'
      onSubmit={(event) => {
        event.preventDefault();
        const code = parseCode(typed);
        setWrong(!code);
        if (code) onJoin({ code, name: null });
      }}
    >
      <label htmlFor={id} className='font-bold'>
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

/** The camps there are, read again and again. */
export function useCampList() {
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
  return { answer, unreachable };
}

/** The camps to go to, with one's own on top where there's a place to make one. */
export function CampList({ onJoin, onNew }: { onJoin: (target: Target | null) => void; onNew?: () => void }) {
  const account = useStore((state) => state.account);
  const error = useStore((state) => state.error);
  const { answer, unreachable } = useCampList();

  const mine = answer?.mine;
  const open = answer?.camps.filter(({ code }) => code === null || code !== mine?.code);
  return (
    <Scrolling>
      <div className='grid min-w-0 grid-cols-1 content-start gap-5'>
        <Problem>{error ?? (unreachable ? "Can't reach the camps. Check your connection." : null)}</Problem>
        {account && onNew && (
          <section className='grid grid-cols-1 gap-2'>
            <h3 className='font-bold'>Your camp</h3>
            {account === 'guest' ? (
              <Button type='button' variant='outline' className='h-14 font-bold' onClick={onNew}>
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
        <section className='grid grid-cols-1 gap-2'>
          <h3 className='font-bold'>Open camps</h3>
          {open ? (
            open.map((camp) => <CampRow key={camp.code} camp={camp} onJoin={() => onJoin(targetOf(camp))} />)
          ) : (
            <div className='h-21.5 animate-pulse rounded-md bg-muted' />
          )}
        </section>
        <CodeField onJoin={onJoin} />
      </div>
    </Scrolling>
  );
}

/** Everything about a camp is decided before it's made, and can be changed there later. */
export function NewCamp({ onMade }: { onMade: (target: Target | null) => void }) {
  const owner = useStore((state) => cleanText(state.name, MAX_CAMP_NAME_LENGTH - "'s camp".length));
  const error = useStore((state) => state.error);
  const joining = useBusy();
  const [details, setDetails] = useState<Details>(() => ({
    // They may not have picked a name yet
    name: owner ? `${owner}'s camp` : 'My camp',
    isPublic: false,
    accountsOnly: false,
    voice: true,
    size: USUAL_PLAYERS,
    tags: [],
    island: 'medium',
    seed: newSeed(),
  }));
  /** Shown as it will be, and made by the server from the same changes. */
  const [sky, setSky] = useState(() => openSky(performance.now(), new Date()));
  const [changes, setChanges] = useState<SkyChange[]>([]);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);
  const latest = useRef(details);

  const change = (next: Details) => {
    latest.current = next;
    setDetails(next);
  };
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
            content: <CampDetails details={details} onChange={change} />,
          },
          {
            name: 'Island',
            content: <IslandPicker isNew picked={details} onChange={(picked) => change({ ...details, ...picked })} />,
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
