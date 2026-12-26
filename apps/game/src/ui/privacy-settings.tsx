import { useState } from 'react';

import { SEEN, SENDERS, type Privacy } from '@campfire/shared';
import { FAILED } from '@/friends';
import { changePrivacy } from '@/privacy';
import { useStore } from '@/store';

import { Problem } from './camps';
import { PickRow, Rows, SwitchRow } from './rows';

const FROM = [
  { name: 'whispers', label: 'Whispers from' },
  { name: 'partyInvites', label: 'Party invites from' },
] as const;

const REQUESTS = [
  { name: 'friendRequests', label: 'Friend requests' },
  { name: 'campInvites', label: 'Invites to camps' },
] as const;

/** What others see of the player and can ask them, wherever they are signed in. */
export function PrivacySettings() {
  const privacy = useStore((state) => state.privacy);
  const [failed, setFailed] = useState(false);
  if (!privacy) return null;

  const change = (changes: Partial<Privacy>) => {
    setFailed(false);
    void changePrivacy(changes).then((worked) => !worked && setFailed(true));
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
          label='Friends see'
          names={{ camp: 'My camp', online: "I'm online", nothing: 'Nothing' }}
          options={SEEN}
          value={privacy.seen}
          onChange={(seen) => change({ seen })}
        />
        {FROM.map(({ name, label }) => (
          <PickRow
            key={name}
            label={label}
            names={{ everyone: 'Everyone', friends: 'Friends', nobody: 'Nobody' }}
            options={SENDERS}
            value={privacy[name]}
            onChange={(senders) => change({ [name]: senders })}
          />
        ))}
        {REQUESTS.map(({ name, label }) => (
          <SwitchRow key={name} label={label} value={privacy[name]} onChange={(on) => change({ [name]: on })} />
        ))}
      </Rows>
      <div className='empty:hidden'>
        <Problem>{failed ? FAILED : null}</Problem>
      </div>
    </>
  );
}
