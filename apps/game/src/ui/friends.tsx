import { X } from 'lucide-react';
import { useEffect, useState } from 'react';

import type { Acquaintance, Friend } from '@campfire/shared';
import type { Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { acceptFriend, blockFriend, dropFriend, inviteFriend, readFriends, unblock } from '@/friends';
import { inviteToParty } from '@/party';
import { useStore } from '@/store';

import { SignInFirst } from './account';
import { Problem, useBusy, useWrong } from './camps';
import { MoreButton, Row, Section, type Run } from './people';
import { Scrolling } from './settings';
import { blockQuestion, Sure } from './sure';

/** How often the list is read again while it's open, in ms. News come by themselves while playing. */
const REFRESH = 5000;

/** How many want to be friends or have the player in their party, if anyone does. */
export function AskingCount({ className = '' }: { className?: string }) {
  const count = useStore(({ friends, partyInvites }) => (friends?.asking.length ?? 0) + partyInvites.length);
  if (!count) return null;
  return (
    <span
      className={`grid h-5 min-w-5 place-items-center rounded-full bg-primary px-1 text-xs font-bold text-primary-foreground tabular-nums ${className}`}
    >
      {count}
      <span className='sr-only'> waiting for an answer</span>
    </span>
  );
}

/** Where a friend is. */
export const statusOf = ({ isOnline, inMenu, player, camp, invites }: Friend) => {
  if (!isOnline) return 'Offline';
  if (inMenu) return 'In the menu';
  if (player) return 'Here with you';
  // At a private camp, or they don't want it seen
  if (!camp) return 'Online';
  return invites ? `Invites you to ${camp.name}` : `At ${camp.name}`;
};

interface ListProps {
  onJoin: (target: Target | null) => void;
  /** Goes to the chat, once there's someone to write to. */
  onWrite: () => void;
}

function FriendRow({ friend, run, onJoin, onWrite }: ListProps & { friend: Friend; run: Run }) {
  const { id, name, isOnline, inMenu, player, camp, inParty, takesCampInvites, takesPartyInvites, takesWhispers } =
    friend;
  const busy = useBusy();
  const here = useStore((state) => state.camp?.about);
  const [more, setMore] = useState<'closed' | 'open' | 'remove' | 'block'>('closed');
  /** The camp they were invited to. */
  const [invited, setInvited] = useState<string | null>();
  const isElsewhere = isOnline && !player;
  /** Whether they were asked to join the party just now. */
  const [asked, setAsked] = useState(false);
  /** Messages are only for those at a camp, and `player` is only their id at the same one. */
  const canWrite = useStore(({ phase }) => phase === 'playing') && isOnline && !inMenu;
  const isAsked = asked && inParty;
  const canInvite = isOnline && (!inParty || isAsked);

  return (
    <Row
      one={friend}
      status={statusOf(friend)}
      buttons={
        <MoreButton
          name={name}
          open={more !== 'closed'}
          onClick={() => setMore(more === 'closed' ? 'open' : 'closed')}
        />
      }
    >
      {isOnline && more === 'closed' && (
        <div className='grid grid-cols-2 gap-2 *:only:col-span-full *:last:odd:col-span-full empty:hidden'>
          {isElsewhere && camp && (
            <Button
              type='button'
              size='sm'
              className='font-bold'
              disabled={busy}
              onClick={() => onJoin(camp.code === null ? null : { code: camp.code, name: camp.name })}
            >
              Join
            </Button>
          )}
          {canWrite && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              disabled={!takesWhispers}
              onClick={() => {
                onWrite();
                useStore.setState({ whisperTo: { id: player ?? id, name, friend: id, write: true }, toParty: false });
              }}
            >
              {takesWhispers ? 'Message' : 'No whispers'}
            </Button>
          )}
          {isElsewhere && here && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              disabled={busy || invited === here.code || !takesCampInvites}
              onClick={() => {
                setInvited(here.code);
                run(
                  inviteFriend(friend).then((worked) => {
                    if (!worked) setInvited(undefined);
                    return worked;
                  }),
                );
              }}
            >
              {!takesCampInvites ? 'No camp invites' : invited === here.code ? 'Invited' : 'Invite here'}
            </Button>
          )}
          {canInvite && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              disabled={isAsked || !takesPartyInvites}
              onClick={() =>
                run(
                  inviteToParty(friend).then((worked) => {
                    setAsked(worked);
                    return worked;
                  }),
                )
              }
            >
              {isAsked ? 'Invited to party' : takesPartyInvites ? 'Invite to party' : 'No party invites'}
            </Button>
          )}
        </div>
      )}
      {more === 'open' && (
        <div className='grid grid-cols-2 gap-2'>
          <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => setMore('remove')}>
            Remove friend
          </Button>
          <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => setMore('block')}>
            Block
          </Button>
        </div>
      )}
      {more === 'remove' && (
        <Sure
          question={`Remove ${name}? You won't see each other here anymore.`}
          action='Remove'
          onYes={() => run(dropFriend(friend))}
          onNo={() => setMore('closed')}
        />
      )}
      {more === 'block' && (
        <Sure
          question={blockQuestion(name)}
          action='Block'
          onYes={() => run(blockFriend(friend))}
          onNo={() => setMore('closed')}
        />
      )}
    </Row>
  );
}

/** Someone who wants to be friends. */
export function AskingRow({ one, run }: { one: Acquaintance; run: Run }) {
  const [blocking, setBlocking] = useState(false);
  return (
    <Row one={one} buttons={<MoreButton name={one.name} open={blocking} onClick={() => setBlocking(!blocking)} />}>
      {blocking ? (
        <Sure
          question={blockQuestion(one.name)}
          action='Block'
          onYes={() => run(blockFriend(one))}
          onNo={() => setBlocking(false)}
        />
      ) : (
        <div className='grid grid-cols-2 gap-2'>
          <Button type='button' size='sm' className='font-bold' onClick={() => run(acceptFriend(one))}>
            Accept
          </Button>
          <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => run(dropFriend(one))}>
            Decline
          </Button>
        </div>
      )}
    </Row>
  );
}

/** Who the player's friends are and where, and who wants to be one. */
export function FriendList({ onJoin, onWrite }: ListProps) {
  const isSignedIn = useStore((state) => state.account === 'signed-in');
  const friends = useStore((state) => state.friends);
  const error = useStore((state) => state.error);
  const [failed, setFailed] = useState(false);
  const wrong = useWrong();

  useEffect(() => {
    void readFriends();
    const timer = setInterval(() => void readFriends(), REFRESH);
    return () => clearInterval(timer);
  }, []);

  if (!isSignedIn) return <SignInFirst>Sign in to add friends, see who is online and go to the same camp.</SignInFirst>;
  if (!friends) return <div className='h-10 animate-pulse rounded-md bg-muted' />;

  const run: Run = (action) => {
    setFailed(false);
    void action.then((worked) => setFailed(!worked));
  };
  return (
    <Scrolling>
      <div className='grid min-w-0 grid-cols-1 content-start gap-6'>
        <Problem>{failed ? (wrong ?? "That didn't work. Check your connection and try again.") : error}</Problem>
        <Section title='Want to be friends'>
          {friends.asking.map((one) => (
            <AskingRow key={one.id} one={one} run={run} />
          ))}
        </Section>
        {friends.friends.length > 0 ? (
          <Section
            title={`${friends.friends.filter((one) => one.isOnline).length} of ${friends.friends.length} online`}
          >
            {friends.friends.map((friend) => (
              <FriendRow key={friend.id} friend={friend} run={run} onJoin={onJoin} onWrite={onWrite} />
            ))}
          </Section>
        ) : (
          <p className='text-muted-foreground'>
            No friends here yet. Walk up to someone at a camp and interact with them to ask, or find them in the list of
            players.
          </p>
        )}
        <Section title='Asked'>
          {friends.asked.map((one) => (
            <Row
              key={one.id}
              one={one}
              status="Hasn't answered yet"
              buttons={
                <Button
                  type='button'
                  variant='ghost'
                  size='icon'
                  className='rounded-full'
                  aria-label={`Don't ask ${one.name} anymore`}
                  title='Take it back'
                  onClick={() => run(dropFriend(one))}
                >
                  <X />
                </Button>
              }
            />
          ))}
        </Section>
        <Section title='Blocked'>
          {friends.blocked.map((one) => (
            <Row
              key={one.id}
              one={one}
              {...(one.isGuest && { status: 'Guest, for a day' })}
              buttons={
                <Button
                  type='button'
                  variant='outline'
                  size='sm'
                  className='font-bold'
                  onClick={() => run(unblock(one))}
                >
                  Unblock
                </Button>
              }
            />
          ))}
        </Section>
      </div>
    </Scrolling>
  );
}
