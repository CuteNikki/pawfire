import { cn } from 'cn';

import { Slider } from '@/components/ui/slider';
import type { Action } from '@/keys';
import type { Settings } from '@/settings';
import type { SoundKind } from '@/sound/kinds';
import { setSettings, useStore } from '@/store';
import { SILENT_AT } from '@/voice/hearing';

import { Choices, OptionGroup, Toggle, TOGGLES } from './options';
import { useKeyName } from './use-key';

const CHANNELS = [
  { microphone: 'microphone', volume: 'voiceVolume', to: 'Nearby microphone', from: 'Nearby volume', action: 'talk' },
  {
    microphone: 'partyMicrophone',
    volume: 'partyVolume',
    to: 'Party microphone',
    from: 'Party volume',
    action: 'party',
  },
] as const satisfies {
  microphone: keyof Settings;
  volume: keyof Settings;
  to: string;
  from: string;
  action: Extract<Action, 'talk' | 'party'>;
}[];

const VOLUMES = [
  { name: 'messageVolume', label: 'Messages' },
  { name: 'menuVolume', label: 'Menus' },
] as const;
/** Those with sounds that can be turned off one by one. */
const MIXED = [
  {
    name: 'natureVolume',
    label: 'Nature',
    kinds: {
      wind: 'Wind',
      waves: 'Waves',
      river: 'River',
      rain: 'Rain',
      thunder: 'Thunder',
      birds: 'Birds',
      insects: 'Insects',
    },
  },
  {
    name: 'worldVolume',
    label: 'Steps and actions',
    kinds: {
      steps: 'Steps',
      bell: 'Collar bells',
      plants: 'Plants',
      water: 'Splashing',
      fishing: 'Fishing',
      fire: 'Fire',
      hugs: 'Cuddles',
      eating: 'Eating',
    },
  },
] as const satisfies { name: keyof Settings; label: string; kinds: Partial<Record<SoundKind, string>> }[];

type VolumeName =
  | (typeof VOLUMES)[number]['name']
  | (typeof MIXED)[number]['name']
  | (typeof CHANNELS)[number]['volume']
  | 'mainVolume';

function Volume({ name, label, disabled }: { name: VolumeName; label: string; disabled?: boolean }) {
  const volume = useStore((state) => state.settings[name]);
  const percent = `${volume}%`;
  return (
    <OptionGroup label={label} value={percent} disabled={disabled}>
      <Slider
        aria-label={label}
        aria-valuetext={percent}
        max={100}
        step={5}
        disabled={disabled}
        value={[volume]}
        onValueChange={([picked = 100]) => setSettings({ [name]: picked })}
      />
    </OptionGroup>
  );
}

/** Turns sounds on and off, one kind at a time. */
function Kinds({ label, kinds }: { label: string; kinds: Partial<Record<SoundKind, string>> }) {
  const silenced = useStore((state) => state.settings.silenced);
  return (
    <fieldset aria-label={`${label} sounds`} className={cn(TOGGLES, 'grid-cols-2 gap-x-6')}>
      {(Object.keys(kinds) as SoundKind[]).map((kind) => (
        <Toggle
          key={kind}
          label={kinds[kind] ?? kind}
          value={!silenced.includes(kind)}
          onChange={(on) =>
            setSettings({ silenced: on ? silenced.filter((one) => one !== kind) : [...silenced, kind] })
          }
        />
      ))}
    </fieldset>
  );
}

/** How loud everything is, and whether and how the player talks with others. */
export function AudioSettings() {
  const settings = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const isGuest = useStore((state) => state.account === 'guest');
  const keys = { talk: useKeyName('talk'), party: useKeyName('party') };
  return (
    <>
      <div className='@lg:col-span-full'>
        <Volume name='mainVolume' label='Everything' />
      </div>
      {MIXED.map(({ name, label, kinds }) => (
        <div key={name} className='grid content-start gap-2.5'>
          <Volume name={name} label={label} />
          <Kinds label={label} kinds={kinds} />
        </div>
      ))}
      {VOLUMES.map(({ name, label }) => (
        <Volume key={name} name={name} label={label} />
      ))}
      <div className='@lg:col-span-full'>
        <Choices
          label='In another tab'
          names={{ all: 'Everything', messages: 'Messages', nothing: 'Nothing' }}
          options={['all', 'messages', 'nothing']}
          value={settings.background}
          onChange={(background) => setSettings({ background })}
        />
      </div>
      <div className='@lg:col-span-full'>
        <Toggle label='Voice chat' value={settings.voice} onChange={(on) => setSettings({ voice: on })}>
          You hear those who are close, and quieter the further away they are, up to {SILENT_AT} meters. The same goes
          for how they hear you. Your party hears you anywhere, and only when you talk to it.
          {isGuest && ' Guests can only listen. Sign in under Account to talk.'}
        </Toggle>
      </div>
      {CHANNELS.map(({ microphone, to, action }) => (
        <Choices
          key={microphone}
          label={to}
          names={{ push: 'Push to talk', open: 'Always on' }}
          options={['push', 'open']}
          value={settings[microphone]}
          note={settings[microphone] === 'push' && device === 'keys' ? `hold ${keys[action]}` : undefined}
          disabled={isGuest || !settings.voice}
          onChange={(picked) => setSettings({ [microphone]: picked })}
        />
      ))}
      {CHANNELS.map(({ volume, from }) => (
        <Volume key={volume} name={volume} label={from} disabled={!settings.voice} />
      ))}
      <Toggle
        label='Noise suppression'
        value={settings.noiseSuppression}
        disabled={isGuest || !settings.voice}
        onChange={(noiseSuppression) => setSettings({ noiseSuppression })}
      >
        Takes out fans and keyboards, but can cut into your voice.
      </Toggle>
      <Toggle
        label='Echo cancellation'
        value={settings.echoCancellation}
        disabled={isGuest || !settings.voice}
        onChange={(echoCancellation) => setSettings({ echoCancellation })}
      >
        Takes out what comes from your speakers. You don't need it with headphones.
      </Toggle>
    </>
  );
}
