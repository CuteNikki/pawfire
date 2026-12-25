import { Crown, Ellipsis, MessageCircle, Users, Volume2, VolumeX } from 'lucide-react';
import { useEffect, useState } from 'react';

import { outranks, USUAL_PLAYERS } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { askFriend, ASKS, relationTo, unblockPlayer, whispered } from '@/friends';
import { isForInterface } from '@/game/controls';
import { useCursor } from '@/mouse';
import { setMuted } from '@/mutes';
import { inviteToParty, partyAsk } from '@/party';
import type { Session } from '@/session';
import { useMenuSound } from '@/sound/interface';
import { myRole, useStore, type Someone } from '@/store';

import { Problem } from './camps';
import { AskingRow } from './friends';
import { InviteRow } from './party';
import { Section, type Run } from './people';
import { RoleBadge } from './role-badge';

/** Whether Tab is held. Whoever is going through the buttons with it keeps it for that. */
function useTabHeld() {
  const [held, setHeld] = useState(false);

  useEffect(() => {
    const listeners = new AbortController();
    const { signal } = listeners;
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.code !== 'Tab' || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.target instanceof Element && event.target.matches('button:focus-visible')) return;
        event.preventDefault();
        setHeld(true);
      },
      { signal },
    );
    window.addEventListener('keyup', (event) => event.code === 'Tab' && setHeld(false), { signal });
    window.addEventListener('blur', () => setHeld(false), { signal });
    return () => listeners.abort();
  }, []);

  return held;
}

/** What can be done about someone, besides writing to them. */
function PlayerActions({
  session,
  id,
  name,
  onDone,
}: {
  session: Session;
  id: string;
  name: string;
  onDone: () => void;
}) {
  const relation = useStore(({ friends }) => relationTo(id, friends));
  const asked = useStore((state) => partyAsk(id, state));
  const mine = useStore(myRole);
  const theirs = useStore(({ players }) => players[id]?.role ?? null);
  const isOwner = useStore(({ players, you }) => (you && players[you]?.isOwner) || false);
  /** Asks once more, or for the reason. */
  const ask = (about: 'block' | 'report' | 'send-out' | 'keep-out' | 'appoint') => {
    useStore.setState({ asking: { about, id, name } });
    onDone();
  };
  return (
    <div className='grid grid-cols-2 gap-2 *:last:odd:col-span-full'>
      <Button
        variant='outline'
        size='sm'
        className='font-bold'
        disabled={relation !== null && relation !== 'asking'}
        onClick={() => {
          void askFriend(id, name);
          onDone();
        }}
      >
        {relation ? ASKS[relation].label : 'Add friend'}
      </Button>
      <Button
        variant='outline'
        size='sm'
        className='font-bold'
        disabled={asked !== null || relation === 'blocked'}
        onClick={() => {
          void inviteToParty({ id, name });
          onDone();
        }}
      >
        {asked ?? 'Invite to party'}
      </Button>
      <Button
        variant='outline'
        size='sm'
        className='font-bold'
        onClick={() => {
          if (relation !== 'blocked') {
            ask('block');
            return;
          }
          void unblockPlayer(id, name);
          onDone();
        }}
      >
        {relation === 'blocked' ? 'Unblock' : 'Block'}
      </Button>
      <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('report')}>
        Report
      </Button>
      {isOwner && !theirs && (
        <>
          <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('send-out')}>
            Send out
          </Button>
          <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('keep-out')}>
            Keep out
          </Button>
        </>
      )}
      {mine && (
        <Button
          variant='outline'
          size='sm'
          className='font-bold'
          onClick={() => {
            session.goTo(id);
            onDone();
          }}
        >
          Go to
        </Button>
      )}
      {outranks(mine, theirs) && (
        <Button
          variant='outline'
          size='sm'
          className='font-bold'
          onClick={() => {
            useStore.setState({ asking: { about: 'measure', target: { player: id }, name, measure: 'warn' } });
            onDone();
          }}
        >
          Moderate
        </Button>
      )}
      {mine === 'developer' && !theirs && (
        <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('appoint')}>
          Pick as mod
        </Button>
      )}
    </div>
  );
}

interface RowProps {
  session: Session;
  id: string;
  someone: Someone;
  isYou: boolean;
  onWhisper: () => void;
}

function PlayerRow({ session, id, someone: { name, isOwner, role, portrait }, isYou, onWhisper }: RowProps) {
  const hasAccounts = useStore((state) => state.account !== null);
  const isBlocked = useStore(({ friends }) => relationTo(id, friends) === 'blocked');
  const hasVoice = useStore((state) => state.channels.near !== null);
  const isMuted = useStore((state) => id in state.muted);
  const [open, setOpen] = useState(false);
  return (
    <li className='grid grid-cols-1 gap-2 px-1.5 py-1'>
      <div className='flex items-center gap-3'>
        <span className='size-10 shrink-0 overflow-hidden rounded-full bg-accent'>
          {portrait && <img src={portrait} alt='' className='size-full' />}
        </span>
        <span className='flex min-w-0 flex-1 items-center gap-1.5 font-bold'>
          <span className='truncate'>{name}</span>
          {isOwner && (
            <span title='Owns this camp' className='shrink-0 text-primary'>
              <Crown aria-hidden className='size-4' />
              <span className='sr-only'>Owns this camp</span>
            </span>
          )}
          <RoleBadge role={role} />
        </span>
        {isYou ? (
          <span className='rounded-full bg-secondary px-2 py-0.5 text-xs font-bold text-muted-foreground'>You</span>
        ) : (
          <span className='flex shrink-0'>
            <Button
              variant='ghost'
              size='icon'
              className='rounded-full'
              aria-label={`Whisper to ${name}`}
              title='Whisper'
              disabled={isBlocked}
              onClick={onWhisper}
            >
              <MessageCircle />
            </Button>
            {hasVoice && (
              <Button
                variant='ghost'
                size='icon'
                className='rounded-full'
                aria-label={`Mute ${name}`}
                aria-pressed={isMuted}
                title={isMuted ? 'Unmute' : 'Mute'}
                disabled={isBlocked}
                onClick={() => void setMuted(id, name, !isMuted)}
              >
                {isMuted ? <VolumeX className='text-destructive' /> : <Volume2 />}
              </Button>
            )}
            {hasAccounts && (
              <Button
                variant='ghost'
                size='icon'
                className='rounded-full'
                aria-label={`More about ${name}`}
                title='More'
                aria-expanded={open}
                onClick={() => setOpen(!open)}
              >
                <Ellipsis />
              </Button>
            )}
          </span>
        )}
      </div>
      {open && <PlayerActions session={session} id={id} name={name} onDone={() => setOpen(false)} />}
    </li>
  );
}

/** Those who wait for an answer, which the number on the button is about. */
function Asks() {
  const invites = useStore((state) => state.partyInvites);
  const asking = useStore(({ friends }) => friends?.asking) ?? [];
  const [failed, setFailed] = useState(false);
  if (!invites.length && !asking.length) return null;

  const run: Run = (action) => {
    setFailed(false);
    void action.then((worked) => setFailed(!worked));
  };
  return (
    <div className='grid grid-cols-1 gap-4 border-b p-3.5'>
      <Problem>{failed ? "That didn't work. Try again in a moment." : null}</Problem>
      <Section title='Invite you to their party'>
        {invites.map((invite) => (
          <InviteRow key={invite.id} invite={invite} run={run} />
        ))}
      </Section>
      <Section title='Want to be friends'>
        {asking.map((one) => (
          <AskingRow key={one.id} one={one} run={run} />
        ))}
      </Section>
    </div>
  );
}

/** How many players there are. Click it, or hold Tab, to see who. */
export function PlayerList({ session }: { session: Session }) {
  const players = useStore((state) => state.players);
  const you = useStore((state) => state.you);
  const about = useStore((state) => state.camp?.about);
  const friends = useStore((state) => state.friends);
  const [clicked, setClicked] = useState(false);
  const held = useTabHeld();
  const open = clicked || held;
  useCursor(open);
  useMenuSound(open);

  const everyone = Object.entries(players);
  // Friends are easy to find, however many others there are
  const place = (id: string) => (id === you ? 0 : relationTo(id, friends) === 'friend' ? 1 : 2);
  const rows = everyone.toSorted(([a, one], [b, two]) => place(a) - place(b) || one.name.localeCompare(two.name));

  return (
    <Popover open={open} onOpenChange={setClicked}>
      <PopoverTrigger asChild>
        <Button
          variant='secondary'
          className='pointer-events-auto rounded-full bg-card px-3 font-bold tabular-nums shadow-md'
          title='Players (Tab)'
        >
          <Users aria-hidden />
          <span className='sr-only'>Players:</span>
          {everyone.length} / {about?.size ?? USUAL_PLAYERS}
        </Button>
      </PopoverTrigger>
      <PopoverContent
        align='end'
        sideOffset={8}
        collisionPadding={12}
        aria-label='Players'
        className='flex max-h-(--radix-popover-content-available-height) w-72 flex-col overflow-hidden rounded-xl p-0 shadow-lg'
        // The keys stay with the game
        onOpenAutoFocus={(event) => event.preventDefault()}
        onCloseAutoFocus={(event) => event.preventDefault()}
      >
        <div className='scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto'>
          <Asks />
          <p className='truncate px-3.5 pt-3 font-bold'>{about?.name}</p>
          <ul className='flex flex-col p-2'>
            {rows.map(([id, someone]) => (
              <PlayerRow
                key={id}
                session={session}
                id={id}
                someone={someone}
                isYou={id === you}
                onWhisper={() => {
                  setClicked(false);
                  useStore.setState({ whisperTo: { ...whispered(id, someone.name), write: true }, toParty: false });
                }}
              />
            ))}
          </ul>
          {rows.length === 1 && (
            <p className='px-3.5 pb-3 text-sm text-muted-foreground'>Nobody else is here right now.</p>
          )}
        </div>
      </PopoverContent>
    </Popover>
  );
}
