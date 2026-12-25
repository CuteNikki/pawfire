import { Slider } from '@/components/ui/slider';
import { setSettings, useStore } from '@/store';
import { SILENT_AT } from '@/voice/hearing';

import { Choices, OptionGroup, Toggle } from './options';

/** Whether and how the player talks with others. */
export function VoiceSettings() {
  const { voice, microphone, voiceVolume } = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const hold = microphone === 'push' && device === 'keys' ? 'hold V' : undefined;
  const volume = `${voiceVolume}%`;
  return (
    <>
      <p className='text-sm text-muted-foreground @lg:col-span-full'>
        You only hear those who are close, and quieter the further away they are, up to {SILENT_AT} meters. The same
        goes for how they hear you.
      </p>
      <Toggle label='Voice chat' value={voice} onChange={(on) => setSettings({ voice: on })} />
      <OptionGroup label='Volume' value={volume} disabled={!voice}>
        <Slider
          aria-label='Volume'
          aria-valuetext={volume}
          max={100}
          step={5}
          disabled={!voice}
          value={[voiceVolume]}
          onValueChange={([picked = 100]) => setSettings({ voiceVolume: picked })}
        />
      </OptionGroup>
      <Choices
        label='Microphone'
        names={{ push: 'Push to talk', open: 'Always on' }}
        options={['push', 'open']}
        value={microphone}
        note={hold}
        disabled={!voice}
        onChange={(picked) => setSettings({ microphone: picked })}
      />
    </>
  );
}
