import { cn } from 'cn';
import { Navigation } from 'lucide-react';
import { useEffect, useRef } from 'react';

import { beside, CAMPFIRE, GOAL_NAMES, type Point } from '@campfire/shared';
import { relationTo } from '@/friends';
import { land } from '@/game/here';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { IslandMap } from './island-map';

/** How far from the fire its name stands, in metres: behind it, as players start in front. */
const BEHIND = 9;

/** Where something is on the map, in percent of its width. The middle is the fire, and north is up. */
const placeOf = ({ x, z }: Point) => {
  const onMap = (metres: number) => `${Math.min(99, Math.max(1, (metres / (land.half * 2) + 0.5) * 100))}%`;
  return { left: onMap(x), top: onMap(z) };
};

function PlaceName({ at, children }: { at: Point; children: string }) {
  return (
    <span
      className='absolute -translate-1/2 rounded-full bg-tag/70 px-2 py-px text-xs font-bold whitespace-nowrap text-tag-foreground'
      style={placeOf(at)}
    >
      {children}
    </span>
  );
}

/** Someone else: a dot, and with their name if the player knows them. */
function Other({ id, dot }: { id: string; dot: (element: HTMLElement | null) => void }) {
  const name = useStore((state) => state.players[id]?.name);
  const isKnown = useStore(
    ({ friends, party }) =>
      relationTo(id, friends) === 'friend' || Boolean(party?.members.some((one) => one.id === id)),
  );
  return (
    <span ref={dot} className={cn('absolute size-0', isKnown && 'z-10')}>
      <span
        title={name}
        className={cn(
          'absolute -translate-1/2 rounded-full border-2 border-tag shadow-sm',
          isKnown ? 'size-4 bg-primary' : 'size-3 bg-tag-foreground',
        )}
      />
      {isKnown && (
        <span className='absolute top-2.5 max-w-28 -translate-x-1/2 truncate rounded-full bg-tag/85 px-2 text-xs font-bold text-tag-foreground'>
          {name}
        </span>
      )}
    </span>
  );
}

/** The island around the player, with everyone on it. */
export function MapPage({ session }: { session: Session }) {
  const ids = useStore((state) => state.players);
  const you = useStore((state) => state.you);
  const others = Object.keys(ids).filter((id) => id !== you);
  const me = useRef<HTMLSpanElement>(null);
  const dots = useRef(new Map<string, HTMLElement>());

  // They move all the time, which React doesn't have to know about
  useEffect(() => {
    let frame = 0;
    const show = () => {
      frame = requestAnimationFrame(show);
      const places = session.whereabouts;
      if (me.current) {
        Object.assign(me.current.style, placeOf(places.me));
        // The arrow points up, which is away from the camera's zero
        me.current.style.rotate = `${Math.PI - places.me.yaw}rad`;
      }
      for (const [id, dot] of dots.current) {
        const place = places.others.get(id);
        dot.hidden = !place;
        if (place) Object.assign(dot.style, placeOf(place));
      }
    };
    show();
    return () => cancelAnimationFrame(frame);
  }, [session]);

  return (
    <IslandMap island={land} className='mx-auto w-full max-w-[calc(100dvh-9rem)] shrink-0'>
      <PlaceName at={beside(CAMPFIRE, land.heading, -BEHIND)}>Camp</PlaceName>
      {land.ways.map(({ to, spots }, i) => {
        const end = spots.at(-1);
        return (
          end && (
            <PlaceName key={i} at={end}>
              {GOAL_NAMES[to]}
            </PlaceName>
          )
        );
      })}
      {others.map((id) => (
        <Other
          key={id}
          id={id}
          dot={(element) => {
            if (element) dots.current.set(id, element);
            else dots.current.delete(id);
          }}
        />
      ))}
      <span ref={me} className='absolute z-20 size-0'>
        <Navigation
          aria-label='You'
          className='absolute size-7 -translate-1/2 -rotate-45 fill-primary stroke-tag stroke-2 drop-shadow'
        />
      </span>
    </IslandMap>
  );
}
