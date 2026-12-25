import { useState } from 'react';

import { SEEN, SENDERS, type Privacy } from '@campfire/shared';
import { FAILED } from '@/friends';
import { changePrivacy } from '@/privacy';
import { useStore } from '@/store';

import { Problem } from './camps';
import { Choices, Toggle } from './options';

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
      <p className='text-sm text-muted-foreground @lg:col-span-full'>
        Players at the same camp always see you, and so do friends you invite there. For your party it's the same as for
        friends, but they always see that you're online.
      </p>
      <Choices
        label='Friends see'
        names={{ camp: 'My camp', online: "I'm online", nothing: 'Nothing' }}
        options={SEEN}
        value={privacy.seen}
        onChange={(seen) => change({ seen })}
      />
      {FROM.map(({ name, label }) => (
        <Choices
          key={name}
          label={label}
          names={{ everyone: 'Everyone', friends: 'Friends', nobody: 'Nobody' }}
          options={SENDERS}
          value={privacy[name]}
          onChange={(senders) => change({ [name]: senders })}
        />
      ))}
      <div className='grid content-start gap-4'>
        {REQUESTS.map(({ name, label }) => (
          <Toggle key={name} label={label} value={privacy[name]} onChange={(on) => change({ [name]: on })} />
        ))}
      </div>
      <div className='empty:hidden @lg:col-span-full'>
        <Problem>{failed ? FAILED : null}</Problem>
      </div>
    </>
  );
}
