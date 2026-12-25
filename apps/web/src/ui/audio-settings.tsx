import type { ReactNode } from 'react';

import { Slider } from '@/components/ui/slider';
import type { Settings } from '@/settings';
import { setSettings, useStore } from '@/store';
import { SILENT_AT } from '@/voice/hearing';

import { Choices, OptionGroup, Toggle } from './options';

const CHANNELS = [
  { microphone: 'microphone', volume: 'voiceVolume', to: 'Nearby microphone', from: 'Nearby volume', key: 'V' },
  {
    microphone: 'partyMicrophone',
    volume: 'partyVolume',
    to: 'Party microphone',
    from: 'Party volume',
    key: 'B',
  },
] as const satisfies { microphone: keyof Settings; volume: keyof Settings; to: string; from: string; key: string }[];

const VOLUMES = [
  { name: 'natureVolume', label: 'Nature' },
  { name: 'worldVolume', label: 'Steps and actions' },
  { name: 'messageVolume', label: 'Messages' },
  { name: 'menuVolume', label: 'Menus' },
] as const;

type VolumeName = (typeof VOLUMES)[number]['name'] | (typeof CHANNELS)[number]['volume'] | 'mainVolume';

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

function Source({ href, children }: { href: string; children: ReactNode }) {
  return (
    <a className='underline underline-offset-2 hover:text-foreground' href={href} target='_blank' rel='noreferrer'>
      {children}
    </a>
  );
}

/** How loud everything is, and whether and how the player talks with others. */
export function AudioSettings() {
  const settings = useStore((state) => state.settings);
  const device = useStore((state) => state.device);
  const isGuest = useStore((state) => state.account === 'guest');
  const disabled = isGuest || !settings.voice;
  return (
    <>
      <div className='@lg:col-span-full'>
        <Volume name='mainVolume' label='Everything' />
      </div>
      {VOLUMES.map(({ name, label }) => (
        <Volume key={name} name={name} label={label} />
      ))}
      <div className='@lg:col-span-full'>
        <Toggle
          label='Voice chat'
          disabled={isGuest}
          value={settings.voice}
          onChange={(on) => setSettings({ voice: on })}
        />
      </div>
      <p className='text-sm text-muted-foreground @lg:col-span-full'>
        You hear those who are close, and quieter the further away they are, up to {SILENT_AT} meters. The same goes for
        how they hear you. Your party hears you anywhere, and only when you talk to it.
        {isGuest && ' Voice chat is only for players with an account. Sign in under Account to use it.'}
      </p>
      {CHANNELS.map(({ microphone, to, key }) => (
        <Choices
          key={microphone}
          label={to}
          names={{ push: 'Push to talk', open: 'Always on' }}
          options={['push', 'open']}
          value={settings[microphone]}
          note={settings[microphone] === 'push' && device === 'keys' ? `hold ${key}` : undefined}
          disabled={disabled}
          onChange={(picked) => setSettings({ [microphone]: picked })}
        />
      ))}
      {CHANNELS.map(({ volume, from }) => (
        <Volume key={volume} name={volume} label={from} disabled={disabled} />
      ))}
      <p className='text-xs text-muted-foreground @lg:col-span-full'>
        The <Source href='https://commons.wikimedia.org/wiki/File:Campfire_sound_ambience.ogg'>campfire</Source> was
        recorded by Glaneur de sons (<Source href='https://creativecommons.org/licenses/by/3.0/'>CC BY 3.0</Source>),
        and the <Source href='https://commons.wikimedia.org/wiki/File:Roue_libre_Campagnolo.oga'>fishing reel</Source>{' '}
        by Ludovic Péron (<Source href='https://creativecommons.org/licenses/by-sa/3.0/'>CC BY-SA 3.0</Source>). Both
        were adjusted.
      </p>
    </>
  );
}
