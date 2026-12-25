import { useEffect, useReducer, useRef, useState } from 'react';

import {
  clockTime,
  placeOf,
  RULE_OPTIONS,
  rulesOf,
  SEASONS,
  WEATHERS,
  type CampTime,
  type Rules,
} from '@campfire/shared';
import { TIMES } from '@/commands';
import { Slider } from '@/components/ui/slider';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Choices, OptionGroup } from './options';

/** How often the clock and the weather are read, in ms. */
const TICK = 500;
/** How long the slider has to rest before everyone gets the new time, in ms, as the arrow keys go there step by step. */
const RESTS = 400;
/** In hours. */
const QUARTER = 0.25;
const LATEST = 24 - QUARTER;

const DAYS = ['never', '10', '20', '40', '60', 'real'] as const;
const SPELLS = ['never', '2', '5', '20'] as const;
const YEARS = ['never', 'calendar', '1', '3', '7'] as const;

/** Names for these and for the value it has now, which can be any other with a command. */
function namesWith<Option extends string>(names: Record<Option, string>, value: string, other: string) {
  return { [value]: other, ...names } as Record<Option, string>;
}

function TimeOfDay({ session, time }: { session: Session; time: CampTime }) {
  /** Where the slider was moved to, until the camp has a new time. */
  const [picked, setPicked] = useState<{ hour: number; before: CampTime } | null>(null);
  const waiting = useRef<{ timer: ReturnType<typeof setTimeout>; send: () => void } | null>(null);

  // Closed before it rested
  useEffect(() => () => waiting.current?.send(), []);

  const change = (hour: number) => {
    if (waiting.current) clearTimeout(waiting.current.timer);
    const send = () => {
      if (waiting.current) clearTimeout(waiting.current.timer);
      waiting.current = null;
      session.changeTime({ hour });
    };
    waiting.current = { send, timer: setTimeout(send, RESTS) };
  };

  const hour = picked?.before === time ? picked.hour : (session.time?.hour ?? time.hour);
  return (
    <OptionGroup label='Time' value={clockTime(hour)}>
      <Slider
        aria-label='Time'
        aria-valuetext={clockTime(hour)}
        min={0}
        max={LATEST}
        step={QUARTER}
        value={[hour]}
        onValueChange={([to = hour]) => setPicked({ hour: to, before: time })}
        onValueCommit={([to = hour]) => change(to)}
      />
    </OptionGroup>
  );
}

/** What it's like at the camp, for everyone there, and how it goes on: the same as the commands do. */
export function CampSettings({ session }: { session: Session }) {
  const camp = useStore((state) => state.camp);
  // Time goes on, and brings other weather
  const [, tick] = useReducer((count: number) => count + 1, 0);
  useEffect(() => {
    const timer = setInterval(tick, TICK);
    return () => clearInterval(timer);
  }, []);
  if (!camp) return null;
  const { time, weather, season } = camp;
  const rules: Rules = rulesOf(time, weather, season);

  const day = !time.moves ? 'never' : time.zone ? 'real' : String(rules.dayMinutes);
  const spell = rules.weatherCycle ? String(rules.weatherMinutes) : 'never';
  const year = !season.moves ? 'never' : String(season.days ?? 'calendar');

  return (
    <>
      <p className='text-sm text-muted-foreground sm:col-span-full'>
        This is for everyone at the camp. A sky of your own is in Settings &gt; View.
      </p>
      <TimeOfDay session={session} time={time} />
      <Choices
        label='A day takes'
        names={namesWith(
          { never: 'Stopped', 10: '10 min', 20: '20 min', 40: '40 min', 60: '1 hour', real: 'Real time' },
          day,
          `${rules.dayMinutes} min`,
        )}
        note={day === 'real' && time.zone ? placeOf(time.zone) : undefined}
        options={DAYS}
        value={day as (typeof DAYS)[number]}
        onChange={(picked) => {
          if (picked === 'never') return session.changeTime(TIMES.stop.change);
          if (picked === 'real') return session.changeTime(TIMES.here.change);
          session.changeRule({ rule: 'dayMinutes', value: Number(picked) });
          if (!time.moves) session.changeTime(TIMES.go.change);
        }}
      />
      <Choices
        label='Weather'
        names={{ clear: 'Clear', cloudy: 'Cloudy', rain: 'Rain', storm: 'Storm', fog: 'Fog', snow: 'Snow' }}
        options={WEATHERS}
        value={session.weather?.kind ?? 'clear'}
        onChange={(picked) => session.changeWeather(picked)}
      />
      <Choices
        label='New weather every'
        names={namesWith(
          { never: 'Never', 2: '2 min', 5: '5 min', 20: '20 min' },
          spell,
          `${rules.weatherMinutes} min`,
        )}
        options={SPELLS}
        short
        value={spell as (typeof SPELLS)[number]}
        onChange={(picked) => {
          if (picked === 'never') return session.changeWeather('stop');
          session.changeRule({ rule: 'weatherMinutes', value: Number(picked) });
          if (!rules.weatherCycle) session.changeWeather('go');
        }}
      />
      <Choices
        label='Season'
        names={{ spring: 'Spring', summer: 'Summer', fall: 'Fall', winter: 'Winter', christmas: 'Christmas' }}
        options={SEASONS}
        value={season.season}
        onChange={(picked) => session.changeSeason(picked)}
      />
      <Choices
        label='New season every'
        names={namesWith(
          { never: 'Never', calendar: 'Calendar', 1: '1 day', 3: '3 days', 7: '7 days' },
          year,
          `${season.days} days`,
        )}
        options={YEARS}
        value={year as (typeof YEARS)[number]}
        onChange={(picked) => {
          if (picked === 'never') return session.changeSeason('stop');
          session.changeRule({ rule: 'seasonDays', value: picked === 'calendar' ? null : Number(picked) });
          if (!season.moves) session.changeSeason('go');
        }}
      />
      <Choices
        label='Auroras'
        names={{ rare: 'Rare', always: 'Every night', never: 'Never' }}
        options={RULE_OPTIONS.auroras}
        value={weather.auroras}
        onChange={(auroras) => session.changeRule({ rule: 'auroras', value: auroras })}
      />
    </>
  );
}
