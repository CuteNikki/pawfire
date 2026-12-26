import { useState } from 'react';

import { DEFAULT_PRIVACY, SEEN, SENDERS, type Privacy } from '@campfire/shared';
import { FAILED } from '@/friends';
import { changePrivacy } from '@/privacy';
import { agreeToRecording } from '@/recording';
import { useStore } from '@/store';

import { Problem } from './camps';
import { Reset } from './reset';
import { PickRow, Rows, SwitchRow } from './rows';

const FROM = [
  { name: 'whispers', label: 'Who can whisper to you', about: 'Whispers are messages that only the two of you see.' },
  {
    name: 'partyInvites',
    label: 'Who can invite you to a party',
    about: 'In a party you play and talk together, wherever you are.',
  },
] as const;

const REQUESTS = [
  { name: 'friendRequests', label: 'Friend requests', about: 'Other players can ask to be your friend.' },
  { name: 'campInvites', label: 'Invites to camps', about: 'Friends can invite you to the camp they are at.' },
] as const;

/** What others see of the player and can ask them, wherever they are signed in. */
export function PrivacySettings() {
  const privacy = useStore((state) => state.privacy);
  const recording = useStore((state) => state.recording);
  const [failed, setFailed] = useState(false);
  if (!privacy) return null;

  const change = (changes: Partial<Privacy>) => {
    setFailed(false);
    void changePrivacy(changes).then((worked) => !worked && setFailed(true));
  };
  /** It takes all of the question to agree, and nothing to stop. */
  const changeRecording = (on: boolean) => {
    setFailed(false);
    if (on) useStore.setState({ asksRecording: true });
    else void agreeToRecording(false).then((worked) => !worked && setFailed(true));
  };
  return (
    <>
      <Rows
        about={
          <p className='text-sm text-muted-foreground'>
            Players at the same camp always see you, and so do friends you invite there. For your party it's the same as
            for friends, but they always see that you're online.
          </p>
        }
      >
        <PickRow
          label='What friends see'
          names={{ camp: 'Where I am', online: "I'm online", nothing: 'Nothing' }}
          options={SEEN}
          value={privacy.seen}
          onChange={(seen) => change({ seen })}
        />
        {FROM.map(({ name, label, about }) => (
          <PickRow
            key={name}
            label={label}
            about={about}
            names={{ everyone: 'Everyone', friends: 'Friends', nobody: 'Nobody' }}
            options={SENDERS}
            value={privacy[name]}
            onChange={(senders) => change({ [name]: senders })}
          />
        ))}
        {REQUESTS.map(({ name, label, about }) => (
          <SwitchRow key={name} label={label} value={privacy[name]} onChange={(on) => change({ [name]: on })}>
            {about}
          </SwitchRow>
        ))}
        {recording !== undefined && (
          <SwitchRow label='Talk in the voice chat' value={recording === true} onChange={changeRecording}>
            The last 60 seconds of what you say are recorded for that, in case someone reports you. Without it, you can
            only listen.
          </SwitchRow>
        )}
      </Rows>
      <Reset
        page='Privacy'
        values={privacy}
        isUsual={(Object.keys(DEFAULT_PRIVACY) as (keyof Privacy)[]).every(
          (name) => privacy[name] === DEFAULT_PRIVACY[name],
        )}
        onReset={() => change(DEFAULT_PRIVACY)}
        onUndo={change}
      />
      <div className='empty:hidden'>
        <Problem>{failed ? FAILED : null}</Problem>
      </div>
    </>
  );
}
