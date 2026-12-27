import { Crown, Ellipsis, MessageCircle, Users, Volume2, VolumeX } from 'lucide-react';
import { useState } from 'react';

import { mayAct, outranks, USUAL_PLAYERS } from '@campfire/shared';
import { dropCampModeratorHere } from '@/camp-team';
import { Button } from '@/components/ui/button';
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover';
import { askFriend, ASKS, relationTo, unblockPlayer, whispered } from '@/friends';
import { useCursor } from '@/mouse';
import { setMuted } from '@/mutes';
import { inviteToParty, partyAsk } from '@/party';
import type { Session } from '@/session';
import { useMenuSound } from '@/sound/interface';
import { campRank, myRole, useStore, writeTo, type Someone } from '@/store';

import { Problem } from './camps';
import { ConnectionSign } from './connection-sign';
import { AskingRow } from './friends';
import { CornerKey } from './key';
import { InviteRow } from './party';
import { Section, type Run } from './people';
import { PlayerVolume } from './player-volume';
import { CampModeratorBadge, RoleBadge } from './role-badge';
import { useKey, useKeyName } from './use-key';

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
  const rank = useStore((state) => campRank(state));
  const theirRank = useStore((state) => campRank(state, id));
  /** Undefined on older servers, which have none. */
  const isHelping = useStore(({ players }) => players[id]?.isCampModerator);
  /** Asks once more, or for the reason. */
  const ask = (about: 'block' | 'report' | 'send-out' | 'keep-out' | 'camp-moderator') => {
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
      {mayAct(rank, theirRank) && !theirs && (
        <>
          <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('send-out')}>
            Send out
          </Button>
          <Button variant='outline' size='sm' className='font-bold' onClick={() => ask('keep-out')}>
            Keep out
          </Button>
        </>
      )}
      {rank === 'owner' && isHelping !== undefined && (
        <Button
          variant='outline'
          size='sm'
          className='col-span-full font-bold'
          onClick={() => {
            if (!isHelping) {
              ask('camp-moderator');
              return;
            }
            void dropCampModeratorHere(id, name);
            onDone();
          }}
        >
          {isHelping ? 'Remove as camp moderator' : 'Make camp moderator'}
        </Button>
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
          Warn or ban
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

function PlayerRow({
  session,
  id,
  someone: { name, isOwner, isCampModerator, role, portrait },
  isYou,
  onWhisper,
}: RowProps) {
  const hasAccounts = useStore((state) => state.account !== null);
  const isBlocked = useStore(({ friends }) => relationTo(id, friends) === 'blocked');
  const hasVoice = useStore((state) => state.channels.near !== null);
  const isMuted = useStore((state) => id in state.muted);
  const [open, setOpen] = useState(false);
  return (
    <li className='grid grid-cols-1 gap-2 px-1.5 py-1.5'>
      <div className='flex items-center gap-3'>
        <span className='size-12 shrink-0 overflow-hidden rounded-full bg-accent'>
          {portrait && <img src={portrait} alt='' className='size-full' />}
        </span>
        <div className='min-w-0 flex-1 leading-snug'>
          <p className='flex items-center gap-1.5 font-bold'>
            <span className='truncate'>{name}</span>
            {isOwner && (
              <span title='Owns this camp' className='shrink-0 text-primary'>
                <Crown aria-hidden className='size-4' />
                <span className='sr-only'>Owns this camp</span>
              </span>
            )}
            {isCampModerator && <CampModeratorBadge />}
            <RoleBadge role={role} />
          </p>
          <ConnectionSign id={id} />
        </div>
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
            {(hasAccounts || hasVoice) && (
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
      {open && hasVoice && <PlayerVolume id={id} name={name} />}
      {open && hasAccounts && <PlayerActions session={session} id={id} name={name} onDone={() => setOpen(false)} />}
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
  const [held, setHeld] = useState(false);
  const key = useKeyName('players');
  useKey('players', () => setHeld(true), { onLift: () => setHeld(false) });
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
          className='pointer-events-auto relative rounded-full bg-card px-3 font-bold tabular-nums shadow-md'
          title={`Players (${key})`}
        >
          <Users aria-hidden />
          <span className='sr-only'>Players:</span>
          <span>
            {everyone.length}
            {/* With every button there can be, the narrowest phones have no room for it */}
            <span className='max-[22rem]:sr-only'> / {about?.size ?? USUAL_PLAYERS}</span>
          </span>
          <CornerKey action='players' />
        </Button>
      </PopoverTrigger>
      <PopoverContent
        align='end'
        sideOffset={8}
        collisionPadding={12}
        aria-label='Players'
        className='flex max-h-(--radix-popover-content-available-height) w-88 max-w-(--radix-popover-content-available-width) flex-col overflow-hidden rounded-xl p-0 shadow-lg'
        // The keys stay with the game
        onOpenAutoFocus={(event) => event.preventDefault()}
        onCloseAutoFocus={(event) => event.preventDefault()}
      >
        <div className='scrollbar-thin [scrollbar-color:var(--input)_transparent] overflow-y-auto'>
          <Asks />
          <p className='truncate px-3.5 pt-3 font-display text-lg leading-normal'>{about?.name}</p>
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
                  writeTo(whispered(id, someone.name));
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
