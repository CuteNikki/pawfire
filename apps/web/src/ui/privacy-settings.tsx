import { useState } from 'react';

import { SEEN, WHISPERERS, type Privacy } from '@campfire/shared';
import { FAILED } from '@/friends';
import { changePrivacy } from '@/privacy';
import { useStore } from '@/store';

import { Problem } from './camps';
import { Choices, Toggle } from './options';

const REQUESTS = [
  { name: 'friendRequests', label: 'Friend requests' },
  { name: 'partyInvites', label: 'Invites to parties' },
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
        Players at the same camp always see you, and so do friends you invite there. Your party always sees that you're
        online.
      </p>
      <Choices
        label='Friends see'
        names={{ camp: 'My camp', online: "I'm online", nothing: 'Nothing' }}
        options={SEEN}
        value={privacy.seen}
        onChange={(seen) => change({ seen })}
      />
      <Choices
        label='Whispers from'
        names={{ everyone: 'Everyone', friends: 'Friends', nobody: 'Nobody' }}
        options={WHISPERERS}
        value={privacy.whispers}
        onChange={(whispers) => change({ whispers })}
      />
      {REQUESTS.map(({ name, label }) => (
        <Toggle key={name} label={label} value={privacy[name]} onChange={(on) => change({ [name]: on })} />
      ))}
      <div className='empty:hidden @lg:col-span-full'>
        <Problem>{failed ? FAILED : null}</Problem>
      </div>
    </>
  );
}
