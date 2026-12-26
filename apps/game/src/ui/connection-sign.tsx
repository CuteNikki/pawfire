import { cn } from 'cn';
import { Signal, SignalHigh, SignalLow, SignalMedium } from 'lucide-react';

import { useStore } from '@/store';

/** What a connection is called and how many bars it has, by the ping in ms up to which it's that good. */
const LEVELS = [
  { upTo: 80, name: 'Very good', bars: Signal },
  { upTo: 150, name: 'Good', bars: SignalHigh },
  { upTo: 300, name: 'Slow', bars: SignalMedium },
  { upTo: Infinity, name: 'Bad', bars: SignalLow },
];

/** How good someone's connection is, which takes a moment to find out for those who have just come. */
export function ConnectionSign({ id }: { id: string }) {
  const ping = useStore((state) => state.pings[id]);
  const level = LEVELS.find(({ upTo }) => ping !== undefined && ping <= upTo);
  const Bars = level?.bars;
  return (
    <span
      title={level && `${level.name} connection`}
      className={cn(
        'flex items-center gap-1 text-sm text-muted-foreground tabular-nums',
        level?.upTo === Infinity && 'text-destructive',
      )}
    >
      <span aria-hidden className='relative size-4 shrink-0'>
        {/* All the bars there could be */}
        <Signal className='absolute inset-0 size-full opacity-25' />
        {Bars && <Bars className='absolute inset-0 size-full' />}
      </span>
      <span className='sr-only'>Ping: </span>
      {ping === undefined ? '-' : `${ping} ms`}
    </span>
  );
}
