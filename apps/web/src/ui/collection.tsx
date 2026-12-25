import { cn } from 'cn';
import { useEffect, useState } from 'react';

import { FINDS, nameOfFind, totalOf, type Caught, type Find } from '@campfire/shared';
import { useStore } from '@/store';

/** The pictures taken so far. */
const pictures = new Map<string, string>();

function FindPicture({ find, known }: { find: Find; known: boolean }) {
  const key = `${find} ${known}`;
  const session = useStore((state) => state.session);
  const [, setTaken] = useState<string>();
  const picture = pictures.get(key);

  useEffect(() => {
    if (pictures.has(key)) return;
    let gone = false;
    void session?.takeFindPicture(find, known).then((taken) => {
      pictures.set(key, taken);
      if (!gone) setTaken(key);
    });
    return () => {
      gone = true;
    };
  }, [find, key, known, session]);

  return (
    picture && (
      <img
        src={picture}
        alt=''
        className={cn('size-full object-cover', !known && 'dark:mix-blend-luminosity dark:brightness-50')}
      />
    )
  );
}

const day = new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' });

function Facts({ caught }: { caught: Caught }) {
  const facts = [
    ['Smallest', `${caught.smallest} cm`],
    ['Biggest', `${caught.biggest} cm`],
    ['First', day.format(caught.first)],
  ];
  return (
    <dl className='grid gap-0.5 text-xs tabular-nums'>
      {facts.map(([label, value]) => (
        <div key={label} className='flex justify-between gap-1'>
          <dt className='text-muted-foreground'>{label}</dt>
          <dd className='font-semibold'>{value}</dd>
        </div>
      ))}
    </dl>
  );
}

function Entry({ find, caught }: { find: Find; caught: Caught | undefined }) {
  return (
    <li className='grid content-start gap-1.5'>
      <div className='relative aspect-7/4 overflow-hidden rounded-lg bg-accent'>
        <FindPicture find={find} known={caught !== undefined} />
        {caught && (
          <span className='absolute top-1.5 right-1.5 rounded-full bg-card px-2 text-xs leading-5 font-bold tabular-nums'>
            <span className='sr-only'>Caught </span>
            {totalOf(caught)}x
          </span>
        )}
      </div>
      <h3 className='text-sm leading-tight font-bold'>
        {caught ? (
          nameOfFind(find)
        ) : (
          <>
            <span aria-hidden className='text-muted-foreground'>
              ???
            </span>
            <span className='sr-only'>Not caught yet</span>
          </>
        )}
      </h3>
      {caught && <Facts caught={caught} />}
    </li>
  );
}

/** How many different things the player has caught, out of all there are. */
export function CollectionCount() {
  const found = useStore((state) => FINDS.filter((find) => state.catches[find]).length);
  return (
    <span className='text-sm font-bold text-muted-foreground tabular-nums'>
      {found}/{FINDS.length}
    </span>
  );
}

/** Everything there is to catch, and what the player has caught of it. */
export function CollectionList() {
  const catches = useStore((state) => state.catches);
  return (
    <ul
      // Gets the focus when it opens, to scroll it with the keys
      data-scroll
      tabIndex={-1}
      aria-label='What there is to catch'
      className='relative -mr-3 grid min-h-0 grow scrollbar-thin [scrollbar-color:var(--input)_transparent] scrollbar-gutter-stable grid-cols-2 content-start gap-x-3 gap-y-4 overflow-y-auto overscroll-contain outline-none @xs:grid-cols-3 @lg:grid-cols-4'
    >
      {FINDS.map((find) => (
        <Entry key={find} find={find} caught={catches[find]} />
      ))}
    </ul>
  );
}
