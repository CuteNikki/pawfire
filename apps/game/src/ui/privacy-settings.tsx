import { useState } from 'react';

import { DEFAULT_PRIVACY, SEEN, SENDERS, type Privacy } from '@campfire/shared';
import { DATA, deleteAccount } from '@/account';
import { Button } from '@/components/ui/button';
import { FAILED } from '@/friends';
import { changePrivacy } from '@/privacy';
import { useStore } from '@/store';

import { DELETE_QUESTION } from './account';
import { Problem } from './camps';
import { Reset } from './reset';
import { ButtonRow, PickRow, ROW, Rows, SwitchRow } from './rows';
import { Sure } from './sure';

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

/** What's stored about them, to have it or to be rid of it. */
function OwnData({ onFail }: { onFail: () => void }) {
  const [deleting, setDeleting] = useState(false);
  return (
    <Rows title='Your data'>
      <ButtonRow
        label='Download your data'
        button={
          <Button asChild variant='outline' size='sm' className='w-26 shrink-0 font-bold'>
            <a href={DATA} download>
              Download
            </a>
          </Button>
        }
      >
        What's stored about you, as a JSON file.
      </ButtonRow>
      {deleting ? (
        <div className={ROW}>
          <Sure
            question={DELETE_QUESTION}
            action='Delete'
            onNo={() => setDeleting(false)}
            onYes={() => {
              setDeleting(false);
              void deleteAccount().then((worked) => !worked && onFail());
            }}
          />
        </div>
      ) : (
        <ButtonRow
          label='Delete your account'
          button={
            <Button
              variant='destructive'
              size='sm'
              className='w-26 shrink-0 font-bold'
              onClick={() => setDeleting(true)}
            >
              Delete
            </Button>
          }
        >
          Your camp and your friends are gone then, too.
        </ButtonRow>
      )}
    </Rows>
  );
}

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
      </Rows>
      <OwnData onFail={() => setFailed(true)} />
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
