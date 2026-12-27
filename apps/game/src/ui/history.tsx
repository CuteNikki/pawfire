import { cn } from 'cn';
import { useCallback, useEffect, useState, type ReactNode } from 'react';

import {
  STAFF_KINDS,
  type CampEdit,
  type CampEvent,
  type Look,
  type StaffEvent,
  type StaffKind,
} from '@campfire/shared';
import { readCampHistory, type CampAddress } from '@/camp-team';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { describeCampEvent, describeEdit, describeStaffEvent } from '@/history-words';
import { momentOf, readStaffHistory } from '@/moderation';

import { Problem } from './camps';
import { Nobody } from './people';
import { Picture } from './picture';
import { PickRow, ROW, Rows } from './rows';
import { useIsShown } from './shown';

/** How often it looks for something new, in ms. */
const REFRESH = 10_000;
/** How long nobody has to type before it's searched, in ms. */
const SETTLED = 300;

interface Part<Event> {
  events: Event[];
  /** What to ask for the older ones with. */
  next: string | null;
}
type Read<Event> = (before: string | null) => Promise<Part<Event> | null>;

/** What was read, with the newest again. Whatever is older than those stays. */
function withNewest<Event extends { id: string }>(old: Part<Event> | null, newest: Part<Event>): Part<Event> {
  const last = newest.events.at(-1)?.id;
  const at = old ? old.events.findIndex(({ id }) => id === last) : -1;
  if (!old || at < 0 || at === old.events.length - 1) return newest;
  return { events: [...newest.events, ...old.events.slice(at + 1)], next: old.next };
}

/** A part of a history at a time, from the newest on, only while it's shown. `read` has to stay the same as long as the same is asked for. */
function usePast<Event extends { id: string }>(read: Read<Event>) {
  const isShown = useIsShown();
  /** With what it's the answer to, as that stays until there's one to something else. */
  const [answer, setAnswer] = useState<{ read: Read<Event>; past: Part<Event> } | null>(null);
  const [failed, setFailed] = useState(false);
  const [isBusy, setIsBusy] = useState(false);
  useEffect(() => {
    if (!isShown) return;
    let isOver = false;
    const look = () =>
      void read(null).then((newest) => {
        if (isOver) return;
        setFailed(!newest);
        if (newest) setAnswer((old) => ({ read, past: old?.read === read ? withNewest(old.past, newest) : newest }));
      });
    look();
    const timer = setInterval(look, REFRESH);
    return () => {
      isOver = true;
      clearInterval(timer);
    };
  }, [read, isShown]);
  const past = answer?.past ?? null;
  const goOn = () => {
    if (!past?.next || answer?.read !== read) return;
    setIsBusy(true);
    void read(past.next).then((older) => {
      setIsBusy(false);
      setFailed(!older);
      if (!older) return;
      setAnswer((old) =>
        old?.read === read ? { read, past: { events: [...old.past.events, ...older.events], next: older.next } } : old,
      );
    });
  };
  return { past, failed, isBusy, goOn };
}

/** What it was before, and what it is since then. */
const Edits = ({ edits }: { edits: readonly CampEdit[] }) =>
  edits.map((edit, at) => {
    const { what, before, after } = describeEdit(edit);
    return (
      // The same part may have been changed more than once, and they only ever get more
      <p key={at}>
        <span className='font-bold'>{what}: </span>
        <span className='text-muted-foreground'>{before} &gt; </span>
        {after}
      </p>
    );
  });

/** Someone did something. */
function Entry({
  look,
  by,
  at,
  what,
  children,
}: {
  look?: Look | null;
  by: string;
  at: number;
  what: string;
  children?: ReactNode;
}) {
  return (
    // What's out of sight costs nothing, however much there is
    <li className={cn(ROW, 'flex gap-3 text-sm [contain-intrinsic-size:auto_4rem] [content-visibility:auto]')}>
      {look !== undefined && (
        <span className='size-10 shrink-0 overflow-hidden rounded-full bg-accent'>
          {look && <Picture look={look} />}
        </span>
      )}
      <div className='grid min-w-0 flex-1 gap-0.5 wrap-anywhere'>
        <p className='flex flex-wrap items-baseline justify-between gap-x-3'>
          <span className='text-base font-bold'>{by}</span>
          <time dateTime={new Date(at).toISOString()} className='text-xs text-muted-foreground'>
            {momentOf(at)}
          </time>
        </p>
        <p>{what}</p>
        {children}
      </div>
    </li>
  );
}

function Past<Event extends { id: string }>({
  title,
  about,
  nothing,
  past: { past, failed, isBusy, goOn },
  children,
}: {
  title?: string;
  about: ReactNode;
  nothing: string;
  past: ReturnType<typeof usePast<Event>>;
  children: (event: Event) => ReactNode;
}) {
  return (
    <>
      <Rows
        list
        {...(title && { title })}
        about={
          <>
            {about}
            <Problem>{failed ? "That didn't work. Check your connection and try again." : null}</Problem>
          </>
        }
      >
        {!past && (
          <li className={ROW}>
            <div className={cn('h-10 rounded-md bg-muted', !failed && 'animate-pulse')} />
          </li>
        )}
        {past?.events.length === 0 && <Nobody>{nothing}</Nobody>}
        {past?.events.map(children)}
      </Rows>
      {past?.next && (
        <Button
          type='button'
          variant='outline'
          className='font-bold @lg:col-span-full'
          disabled={isBusy}
          onClick={goOn}
        >
          Show older ones
        </Button>
      )}
    </>
  );
}

/** What the owner of a camp and its camp moderators did there. */
export function CampHistory({ camp }: { camp: CampAddress }) {
  const read = useCallback<Read<CampEvent>>(
    async (before) => {
      const answer = await readCampHistory(camp, before);
      return answer && { events: answer.events, next: answer.more ? (answer.events.at(-1)?.id ?? null) : null };
    },
    [camp],
  );
  return (
    <Past
      past={usePast(read)}
      nothing='Nothing yet. What you and your camp moderators change is here then.'
      about={
        <p className='text-sm text-muted-foreground'>
          What happened at this camp in the last 90 days. Only its owner and its camp moderators see it.
        </p>
      }
    >
      {(event) => (
        <Entry key={event.id} look={event.by.look} by={event.by.name} at={event.at} what={describeCampEvent(event)}>
          <Edits edits={event.edits} />
        </Entry>
      )}
    </Past>
  );
}

const KINDS: Record<StaffKind | 'all', string> = {
  all: 'All',
  players: 'Bans',
  reports: 'Reports',
  unseen: 'Unseen',
  others: 'Others',
};

/** What everyone who looks after the game did. */
export function StaffHistory() {
  const [kind, setKind] = useState<StaffKind | 'all'>('all');
  const [typed, setTyped] = useState('');
  const [name, setName] = useState('');
  useEffect(() => {
    const timer = setTimeout(() => setName(typed.trim()), SETTLED);
    return () => clearTimeout(timer);
  }, [typed]);
  const read = useCallback<Read<StaffEvent>>(
    (before) => readStaffHistory(kind === 'all' ? null : kind, name, before),
    [kind, name],
  );
  return (
    <>
      <Rows
        about={
          <p className='text-sm text-muted-foreground'>
            What game moderators and developers did in the last year, about the whole game.
          </p>
        }
      >
        <PickRow label='Show' names={KINDS} options={['all', ...STAFF_KINDS]} value={kind} onChange={setKind} />
        <div className={ROW}>
          <Input
            aria-label='Search the history'
            placeholder='Search by name'
            value={typed}
            autoComplete='off'
            onChange={({ target }) => setTyped(target.value)}
          />
        </div>
      </Rows>
      <Past past={usePast(read)} nothing={name || kind !== 'all' ? 'Nothing like that.' : 'Nothing yet.'} about={null}>
        {(event) => {
          const [what, more] = describeStaffEvent(event);
          return (
            <Entry key={event.id} by={event.by} at={event.at} what={what}>
              {more && <p className='text-muted-foreground'>{more}</p>}
              <Edits edits={event.edits} />
            </Entry>
          );
        }}
      </Past>
    </>
  );
}
