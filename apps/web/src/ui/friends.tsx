import { Ellipsis, X } from 'lucide-react';
import { useEffect, useState, type ReactNode } from 'react';

import type { Acquaintance, Friend } from '@campfire/shared';
import { signIn } from '@/account';
import type { Target } from '@/camps';
import { Button } from '@/components/ui/button';
import { acceptFriend, blockFriend, dropFriend, inviteFriend, readFriends, unblock } from '@/friends';
import { useStore } from '@/store';

import { Problem, useBusy } from './camps';
import { Picture } from './picture';
import { Scrolling } from './settings';
import { blockQuestion, Sure } from './sure';

/** How often the list is read again while it's open, in ms. News come by themselves while playing. */
const REFRESH = 5000;

/** How many want to be friends, if anyone does. */
export function AskingCount({ className = '' }: { className?: string }) {
  const count = useStore((state) => state.friends?.asking.length ?? 0);
  if (!count) return null;
  return (
    <span
      className={`grid h-5 min-w-5 place-items-center rounded-full bg-primary px-1 text-xs font-bold text-primary-foreground tabular-nums ${className}`}
    >
      {count}
      <span className='sr-only'> want to be friends</span>
    </span>
  );
}

type Run = (action: Promise<boolean>) => void;

function Row({
  one: { name, look },
  status,
  buttons,
  children,
}: {
  one: Acquaintance;
  status?: string;
  buttons?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <li className='grid gap-2'>
      <div className='flex items-center gap-3'>
        <span className='size-10 shrink-0 overflow-hidden rounded-full bg-accent'>
          {look && <Picture look={look} />}
        </span>
        <div className='min-w-0 flex-1 leading-snug'>
          <p className='truncate font-bold'>{name}</p>
          {status && <p className='truncate text-sm text-muted-foreground'>{status}</p>}
        </div>
        {buttons}
      </div>
      {children}
    </li>
  );
}

function MoreButton({ name, open, onClick }: { name: string; open: boolean; onClick: () => void }) {
  return (
    <Button
      type='button'
      variant='ghost'
      size='icon'
      className='rounded-full'
      aria-label={`More about ${name}`}
      title='More'
      aria-expanded={open}
      onClick={onClick}
    >
      <Ellipsis />
    </Button>
  );
}

/** Where a friend is. */
export const statusOf = ({ isOnline, player, camp, invites }: Friend) => {
  if (!isOnline) return 'Offline';
  if (player) return 'Here with you';
  if (!camp) return 'At a private camp';
  return invites ? `Invites you to ${camp.name}` : `At ${camp.name}`;
};

function FriendRow({ friend, run, onJoin }: { friend: Friend; run: Run; onJoin: (target: Target | null) => void }) {
  const { name, isOnline, player, camp } = friend;
  const busy = useBusy();
  const here = useStore((state) => state.camp?.about);
  const [more, setMore] = useState<'closed' | 'open' | 'remove' | 'block'>('closed');
  /** The camp they were invited to. */
  const [invited, setInvited] = useState<string | null>();
  const isElsewhere = isOnline && !player;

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
      {isElsewhere && (camp || here) && more === 'closed' && (
        <div className='grid auto-cols-fr grid-flow-col gap-2'>
          {camp && (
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
          {here && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              disabled={busy || invited === here.code}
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
              {invited === here.code ? 'Invited' : 'Invite here'}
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
function AskingRow({ one, run }: { one: Acquaintance; run: Run }) {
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

function Section({ title, children }: { title: string; children: ReactNode[] }) {
  if (!children.length) return null;
  return (
    <section className='grid gap-3'>
      <h3 className='text-sm font-bold'>{title}</h3>
      <ul className='grid gap-4'>{children}</ul>
    </section>
  );
}

/** Who the player's friends are and where, and who wants to be one. */
export function FriendList({ onJoin }: { onJoin: (target: Target | null) => void }) {
  const isSignedIn = useStore((state) => state.account === 'signed-in');
  const friends = useStore((state) => state.friends);
  // Before playing, it's on the card that this closes for
  const error = useStore((state) => (state.camp ? state.error : null));
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    void readFriends();
    const timer = setInterval(() => void readFriends(), REFRESH);
    return () => clearInterval(timer);
  }, []);

  if (!isSignedIn) {
    return (
      <div className='grid gap-4'>
        <p>Sign in to add friends, see who is online and go to the same camp.</p>
        <Button type='button' size='lg' className='font-bold' onClick={signIn}>
          Sign in with Discord
        </Button>
      </div>
    );
  }
  if (!friends) return <div className='h-10 animate-pulse rounded-md bg-muted' />;

  const run: Run = (action) => {
    setFailed(false);
    void action.then((worked) => setFailed(!worked));
  };
  return (
    <Scrolling>
      <div className='grid min-w-0 content-start gap-6'>
        <Problem>{failed ? "That didn't work. Check your connection and try again." : error}</Problem>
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
              <FriendRow key={friend.id} friend={friend} run={run} onJoin={onJoin} />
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
