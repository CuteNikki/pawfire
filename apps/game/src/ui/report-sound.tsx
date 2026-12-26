import { Pause, Play } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';

import type { Report } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Slider } from '@/components/ui/slider';
import { readReportSound } from '@/moderation';
import { useStore } from '@/store';

const timeOf = (seconds: number) => `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;

/** Plays what someone said. It's only loaded once somebody wants to hear it. */
function Player({ report }: { report: string }) {
  const audio = useRef<HTMLAudioElement>(null);
  const [address, setAddress] = useState<string | null>(null);
  const [state, setState] = useState<'idle' | 'loading' | 'playing' | 'failed'>('idle');
  const [at, setAt] = useState(0);
  const [duration, setDuration] = useState(0);
  const volume = useStore((store) => Math.min(1, store.settings.voiceVolume / 100));

  useEffect(() => {
    if (!address) return;
    return () => URL.revokeObjectURL(address);
  }, [address]);
  useEffect(() => {
    if (audio.current) audio.current.volume = volume;
  }, [volume]);

  const press = async () => {
    if (state === 'playing') {
      audio.current?.pause();
      return;
    }
    if (address) {
      void audio.current?.play();
      return;
    }
    setState('loading');
    const sound = await readReportSound(report);
    if (sound) setAddress(URL.createObjectURL(sound));
    else setState('failed');
  };
  const isPlaying = state === 'playing';

  if (state === 'failed') return <p className='text-muted-foreground'>What they said isn&apos;t there anymore.</p>;
  return (
    <div className='flex items-center gap-3'>
      {/* oxlint-disable-next-line jsx-a11y/media-has-caption -- nobody knows what they say */}
      <audio
        ref={audio}
        src={address ?? undefined}
        autoPlay
        onLoadedMetadata={({ currentTarget }) => setDuration(currentTarget.duration)}
        onTimeUpdate={({ currentTarget }) => setAt(currentTarget.currentTime)}
        onPlay={() => setState('playing')}
        onPause={() => setState('idle')}
      />
      <Button
        type='button'
        variant='outline'
        size='icon-sm'
        className='shrink-0 rounded-full'
        aria-label={isPlaying ? 'Pause' : 'Listen to what they said'}
        title={isPlaying ? 'Pause' : 'Listen'}
        disabled={state === 'loading'}
        onClick={() => void press()}
      >
        {isPlaying ? <Pause /> : <Play />}
      </Button>
      <Slider
        aria-label='Where to listen'
        aria-valuetext={timeOf(at)}
        min={0}
        max={duration || 1}
        step={1}
        value={[at]}
        disabled={!duration}
        onValueChange={([to = 0]) => {
          setAt(to);
          if (audio.current) audio.current.currentTime = to;
        }}
      />
      {/* As wide as it gets */}
      <span className='w-21 shrink-0 text-right text-muted-foreground tabular-nums'>
        {timeOf(at)} / {duration ? timeOf(duration) : '-:--'}
      </span>
    </div>
  );
}

/** What someone said a minute before and after they were reported for it. */
export function ReportSound({ report: { id, sound } }: { report: Report }) {
  if (sound === null) return null;
  if (sound === 'there') return <Player report={id} />;
  return (
    <p className='text-muted-foreground'>
      {sound === 'soon'
        ? 'What they say is still being recorded, for a minute after the report.'
        : "They didn't say anything a minute before or after that."}
    </p>
  );
}
