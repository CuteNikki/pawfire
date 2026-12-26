import { cn } from 'cn';
import { Navigation } from 'lucide-react';
import { useEffect, useLayoutEffect, useRef } from 'react';

import { beside, CAMPFIRE, GOAL_NAMES, type Point } from '@campfire/shared';
import { relationTo } from '@/friends';
import { land } from '@/game/here';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { IslandMap } from './island-map';
import { Zoomable } from './zoomable';

/** How far from the fire its name stands, in metres: behind it, as players start in front. */
const BEHIND = 9;
/** How far names move out of each other's way, in lines to the side and up or down, the closest first. */
const NUDGES = [-5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5]
  .flatMap((aside) => [-3, -2.5, -2, -1.5, -1, -0.5, 0, 0.5, 1, 1.5, 2, 2.5, 3].map((up) => ({ aside, up })))
  .toSorted((a, b) => Math.hypot(a.aside, a.up) - Math.hypot(b.aside, b.up));

/** Where something is on the map, in parts of its width. The middle is the fire, and north is up. */
const partOf = (metres: number) => Math.min(0.99, Math.max(0.01, metres / (land.half * 2) + 0.5));
const placeOf = ({ x, z }: Point) => ({ left: `${partOf(x) * 100}%`, top: `${partOf(z) * 100}%` });

/** Moves names until none covers another and all are whole on the map, as far as there's room. The first ones stay put. */
function spreadOut(names: HTMLElement) {
  const { offsetWidth: width, offsetHeight: height } = names;
  const taken: { x: number; y: number; wide: number }[] = [];
  for (const name of names.children) {
    if (!(name instanceof HTMLElement)) continue;
    const { offsetWidth: wide, offsetHeight: high, offsetLeft: left, offsetTop: top } = name;
    const spots = NUDGES.map(({ aside, up }) => ({
      x: Math.min(width - wide, Math.max(0, left - wide / 2 + aside * high)),
      y: Math.min(height - high, Math.max(0, top - high / 2 + up * high)),
      wide,
    }));
    const isFree = ({ x, y }: { x: number; y: number }) =>
      taken.every((one) => x >= one.x + one.wide || x + wide <= one.x || Math.abs(y - one.y) >= high);
    const spot = spots.find(isFree) ?? spots[0];
    if (!spot) continue;
    taken.push(spot);
    name.style.translate = `${spot.x - left}px ${spot.y - top}px`;
  }
}

/** What there is on the island, by name. */
function PlaceNames() {
  const names = useRef<HTMLDivElement>(null);
  const places = [
    { name: 'Camp', at: beside(CAMPFIRE, land.heading, -BEHIND) },
    ...land.ways.flatMap(({ to, spots }) => {
      const at = spots.at(-1);
      return at ? [{ name: GOAL_NAMES[to], at }] : [];
    }),
    // No way leads there
    ...land.spots.filter(({ isApart }) => isApart).map((spot) => ({ name: GOAL_NAMES[spot.kind], at: spot })),
  ];

  useLayoutEffect(() => {
    const { current } = names;
    if (!current) return;
    const watcher = new ResizeObserver(() => spreadOut(current));
    watcher.observe(current);
    spreadOut(current);
    return () => watcher.disconnect();
  });

  return (
    <div ref={names} className='@container absolute inset-0'>
      {places.map(({ name, at }, i) => (
        <span
          key={i}
          className='absolute rounded-full bg-tag/70 px-[0.5em] text-[clamp(0.5rem,1.9cqw,0.75rem)] leading-normal font-bold whitespace-nowrap text-tag-foreground'
          style={placeOf(at)}
        >
          {name}
        </span>
      ))}
    </div>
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
    <Zoomable
      className='mx-auto aspect-square w-full max-w-[calc(100dvh-9rem)] shrink-0'
      focus={() => {
        const { x, z } = session.whereabouts.me;
        return { x: partOf(x), y: partOf(z) };
      }}
    >
      {(detailed) => (
        <IslandMap island={land} detailed={detailed} className='size-full'>
          <PlaceNames />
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
      )}
    </Zoomable>
  );
}
