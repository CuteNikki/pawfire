import { Volume2 } from 'lucide-react';

import { Slider } from '@/components/ui/slider';
import { setVolume } from '@/mutes';
import { useStore } from '@/store';
import { PLAYER_VOLUME, volumeOf } from '@/volumes';

/** How loud someone's voice is, only for the player. */
export function PlayerVolume({ id, name }: { id: string; name: string }) {
  const volume = useStore((state) => volumeOf(id, state));
  return (
    <div className='flex h-8 items-center gap-3 text-sm' title='How loud their voice is for you'>
      <Volume2 aria-hidden className='size-4 shrink-0 text-muted-foreground' />
      <Slider
        aria-label={`Volume of ${name}`}
        aria-valuetext={`${volume}%`}
        min={PLAYER_VOLUME.least}
        max={PLAYER_VOLUME.most}
        step={PLAYER_VOLUME.step}
        value={[volume]}
        onValueChange={([picked = volume]) => setVolume(id, picked)}
      />
      <span className='w-10 shrink-0 text-right text-muted-foreground tabular-nums'>{volume}%</span>
    </div>
  );
}
