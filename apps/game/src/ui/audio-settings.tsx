import { Volume2, VolumeX } from 'lucide-react';
import type { ReactNode } from 'react';

import type { Action } from '@/keys';
import { VOICE_DISTANCE, type Settings } from '@/settings';
import type { SoundKind } from '@/sound/kinds';
import { setSettings, useStore } from '@/store';

import { MicrophoneSettings } from './microphone-settings';
import { ResetPage } from './reset';
import { PickRow, Rows, SliderRow, SwitchRow } from './rows';
import { useKeyName } from './use-key';

const CHANNELS = [
  {
    microphone: 'microphone',
    volume: 'voiceVolume',
    to: 'Talking to players nearby',
    from: 'Volume of players nearby',
    action: 'talk',
  },
  {
    microphone: 'partyMicrophone',
    volume: 'partyVolume',
    to: 'Talking to your party',
    from: 'Volume of your party',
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
  { name: 'messageVolume', label: 'Chat and notifications' },
  { name: 'menuVolume', label: 'Menus and buttons' },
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

function Volume({
  name,
  label,
  disabled = false,
  children,
}: {
  name: VolumeName;
  label: string;
  disabled?: boolean;
  children?: ReactNode;
}) {
  const volume = useStore((state) => state.settings[name]);
  return (
    <SliderRow
      label={label}
      text={`${volume}%`}
      max={100}
      step={5}
      disabled={disabled}
      value={volume}
      onChange={(picked) => setSettings({ [name]: picked })}
    >
      {children}
    </SliderRow>
  );
}

/** Turns sounds on and off, one kind at a time. */
function Kinds({ label, kinds }: { label: string; kinds: Partial<Record<SoundKind, string>> }) {
  const silenced = useStore((state) => state.settings.silenced);
  return (
    <fieldset aria-label={`${label} sounds`} className='col-span-full grid grid-cols-2 gap-2 @lg:grid-cols-4'>
      {(Object.keys(kinds) as SoundKind[]).map((kind) => {
        const isOn = !silenced.includes(kind);
        const Icon = isOn ? Volume2 : VolumeX;
        return (
          <label
            key={kind}
            className='relative flex h-8 cursor-pointer items-center gap-2 rounded-md border px-2.5 text-xs font-semibold text-muted-foreground transition-colors hover:bg-accent has-checked:bg-muted has-checked:text-foreground has-focus-visible:outline-3 has-focus-visible:outline-ring @2xs:text-sm'
          >
            <input
              type='checkbox'
              className='sr-only'
              checked={isOn}
              onChange={() =>
                setSettings({ silenced: isOn ? [...silenced, kind] : silenced.filter((one) => one !== kind) })
              }
            />
            <Icon aria-hidden className={isOn ? 'size-4 shrink-0 text-primary' : 'size-4 shrink-0'} />
            {kinds[kind]}
          </label>
        );
      })}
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
      <Rows title='Volume'>
        <Volume name='mainVolume' label='Overall' />
        {MIXED.map(({ name, label, kinds }) => (
          <Volume key={name} name={name} label={label}>
            <Kinds label={label} kinds={kinds} />
          </Volume>
        ))}
        {VOLUMES.map(({ name, label }) => (
          <Volume key={name} name={name} label={label} />
        ))}
        <PickRow
          label='In the background'
          about='What you hear from another tab or app. Messages includes voice chat.'
          names={{ all: 'Everything', messages: 'Messages', nothing: 'Nothing' }}
          options={['all', 'messages', 'nothing']}
          value={settings.background}
          onChange={(background) => setSettings({ background })}
        />
      </Rows>
      <Rows title='Voice chat'>
        <SwitchRow label='Hear and talk to others' value={settings.voice} onChange={(on) => setSettings({ voice: on })}>
          With players nearby, and with your party wherever they are.
          {isGuest && ' Guests can only listen. Sign in under Account to talk.'}
        </SwitchRow>
        <SliderRow
          label='How far you hear others'
          about='Voices get quieter until then.'
          text={`${settings.hearsUntil} m`}
          min={VOICE_DISTANCE.least}
          max={VOICE_DISTANCE.most}
          step={VOICE_DISTANCE.step}
          value={settings.hearsUntil}
          disabled={!settings.voice}
          onChange={(hearsUntil) => setSettings({ hearsUntil })}
        />
        <SliderRow
          label='How far others hear you'
          about='Nobody further away gets your voice, however far they hear.'
          text={`${settings.heardUntil} m`}
          min={VOICE_DISTANCE.least}
          max={VOICE_DISTANCE.most}
          step={VOICE_DISTANCE.step}
          value={settings.heardUntil}
          disabled={isGuest || !settings.voice}
          onChange={(heardUntil) => setSettings({ heardUntil })}
        />
        {CHANNELS.map(({ volume, from }) => (
          <Volume key={volume} name={volume} label={from} disabled={!settings.voice} />
        ))}
        {CHANNELS.map(({ microphone, to, action }) => (
          <PickRow
            key={microphone}
            label={to}
            about={
              device === 'touch'
                ? 'Push to talk keeps your microphone off until you tap its button.'
                : device === 'keys'
                  ? `Push to talk only turns your microphone on while you hold ${keys[action]}.`
                  : 'Push to talk only turns your microphone on while you hold its button.'
            }
            names={{ push: 'Push to talk', open: 'Always on' }}
            options={['push', 'open']}
            value={settings[microphone]}
            disabled={isGuest || !settings.voice}
            onChange={(picked) => setSettings({ [microphone]: picked })}
          />
        ))}
        <MicrophoneSettings disabled={isGuest || !settings.voice} />
        <SwitchRow
          label='Noise suppression'
          value={settings.noiseSuppression}
          disabled={isGuest || !settings.voice}
          onChange={(noiseSuppression) => setSettings({ noiseSuppression })}
        >
          Takes out noise around you, such as fans and keyboards, but can make your voice sound worse.
        </SwitchRow>
        <SwitchRow
          label='Echo cancellation'
          value={settings.echoCancellation}
          disabled={isGuest || !settings.voice}
          onChange={(echoCancellation) => setSettings({ echoCancellation })}
        >
          Keeps others from hearing themselves through your speakers, but can cut out your voice. You don't need it with
          headphones.
        </SwitchRow>
      </Rows>
      <ResetPage page='audio' name='Audio' />
    </>
  );
}
