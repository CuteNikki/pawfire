import { cn } from 'cn';
import {
  Ban,
  DoorClosed,
  DoorOpen,
  Flag,
  Gavel,
  Hand,
  HandHeart,
  Headset,
  Heart,
  MessageCircle,
  MessageCircleOff,
  MicOff,
  Music,
  Shield,
  Tent,
  TentTree,
  TriangleAlert,
  Undo2,
  UserPlus,
  UserRound,
  Utensils,
  Volume2,
  VolumeX,
} from 'lucide-react';
import { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';

import { mayAct, MEASURES, outranks, type Measure } from '@campfire/shared';
import { dropCampModeratorHere } from '@/camp-team';
import { Button } from '@/components/ui/button';
import { askFriend, ASKS, relationTo, unblockPlayer, whispered } from '@/friends';
import { setMuted } from '@/mutes';
import { inviteToParty, partyAsk } from '@/party';
import type { Session } from '@/session';
import { campRank, myRole, useStore, writeTo, type Asking } from '@/store';

import { ActionKey, KEY_IN } from './key';
import { useKey } from './use-key';
import { groupOf, Wheel, type Entry, type Slice } from './wheel';

/** What is asked about once more, or needs a reason. */
type Asked = Exclude<Asking['about'], 'measure' | 'game-moderator'>;
type Interaction =
  | 'give'
  | 'pat'
  | 'hug'
  | 'dance'
  | 'whisper'
  | 'friend'
  | 'party'
  | 'mute'
  | 'unblock'
  | 'drop-camp-moderator'
  | Asked
  | `measure ${Measure}`;

const ASKED: readonly Interaction[] = ['block', 'report', 'send-out', 'keep-out', 'camp-moderator'] satisfies Asked[];
const isAsked = (interaction: Interaction): interaction is Asked => ASKED.includes(interaction);

const MEASURE_SLICES: readonly Slice<Interaction>[] = [
  { id: 'measure warn', label: 'Warn', icon: TriangleAlert },
  { id: 'measure kick', label: 'Kick', icon: DoorOpen },
  { id: 'measure chat', label: 'Chat ban', icon: MessageCircleOff },
  { id: 'measure voice', label: 'Voice ban', icon: MicOff },
  { id: 'measure game', label: 'Ban', icon: Gavel },
];

interface Props {
  session: Session;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

/** What two cats can do together. The name of whoever is close enough shows the key for it. */
export function InteractWheel({ session, open, onOpenChange }: Props) {
  const neighbor = useStore((state) => state.neighbor);
  const name = useStore(({ players }) => (neighbor ? players[neighbor.id]?.name : undefined));
  const hasAccounts = useStore((state) => state.account !== null);
  const relation = useStore(({ friends }) => (neighbor ? relationTo(neighbor.id, friends) : null));
  const role = useStore(myRole);
  const theirs = useStore(({ players }) => (neighbor && players[neighbor.id]?.role) || null);
  const rank = useStore((state) => campRank(state));
  const theirRank = useStore((state) => (neighbor ? campRank(state, neighbor.id) : null));
  /** Undefined on older servers, which have none. */
  const isHelping = useStore(({ players }) => (neighbor ? players[neighbor.id]?.isCampModerator : undefined));
  const there = neighbor !== null && name !== undefined;
  const hasVoice = useStore((state) => state.channels.near !== null);
  const isMuted = useStore(({ muted }) => neighbor !== null && neighbor.id in muted);
  const friend = useStore(({ friends }) => friends?.friends.find(({ player }) => player && player === neighbor?.id));
  const asked = useStore((state) => neighbor && partyAsk(neighbor.id, state));
  /** Only friends know before they ask. */
  const takesInvites = friend?.takesPartyInvites !== false;
  const isBlocked = relation === 'blocked';
  /** Whether they are waiting for a hug. */
  const waits = neighbor?.open === true && !isBlocked;
  const treat = isBlocked ? null : (neighbor?.treat ?? null);
  const shown = open && there;
  const hungry = neighbor?.hungry === true && !isBlocked;
  const dances = neighbor?.dances === true;
  /** As of when it was opened, as the slices would move under the pointer. */
  const [danced, setDanced] = useState(dances);
  const [gives, setGives] = useState(hungry);
  if (!shown && danced !== dances) setDanced(dances);
  if (!shown && gives !== hungry) setGives(hungry);

  // Whoever it's about stays the same until it's closed
  useEffect(() => {
    session.keepNeighbor(shown);
    return () => session.keepNeighbor(false);
  }, [session, shown]);

  // They walked off
  useEffect(() => {
    if (open && !there) onOpenChange(false);
  }, [open, there, onOpenChange]);

  /** What is about them as a player. */
  const manage: Slice<Interaction>[] = [
    ...(hasAccounts
      ? [
          { id: 'friend' as const, icon: UserPlus, ...(relation ? ASKS[relation] : { label: 'Add friend' }) },
          {
            id: 'party' as const,
            label: asked ?? (takesInvites ? 'Invite to party' : 'No party invites'),
            icon: Headset,
            disabled: asked !== null || !takesInvites || isBlocked,
          },
        ]
      : []),
    ...(hasVoice
      ? [
          {
            id: 'mute' as const,
            label: isMuted ? 'Unmute' : 'Mute',
            icon: isMuted ? Volume2 : VolumeX,
            disabled: isBlocked,
          },
        ]
      : []),
    ...(hasAccounts
      ? [
          isBlocked
            ? { id: 'unblock' as const, label: 'Unblock', icon: Undo2 }
            : { id: 'block' as const, label: 'Block', icon: Ban },
          { id: 'report' as const, label: 'Report', icon: Flag },
        ]
      : []),
  ];
  /** For the owner of the camp and those who help, which has nothing to do with those who look after the whole game. */
  const camp: Slice<Interaction>[] = [
    ...(mayAct(rank, theirRank) && !theirs
      ? [
          { id: 'send-out' as const, label: 'Send out', icon: DoorOpen },
          { id: 'keep-out' as const, label: 'Keep out', icon: DoorClosed },
        ]
      : []),
    ...(rank === 'owner' && isHelping !== undefined
      ? [
          isHelping
            ? { id: 'drop-camp-moderator' as const, label: 'Remove camp moderator', icon: TentTree }
            : { id: 'camp-moderator' as const, label: 'Make camp moderator', icon: TentTree },
        ]
      : []),
  ];
  const moderation = outranks(role, theirs) ? [...MEASURE_SLICES] : [];
  const slices: Entry<Interaction>[] = [
    {
      id: 'group cuddle',
      label: 'Cuddle',
      icon: HandHeart,
      disabled: isBlocked,
      slices: [
        { id: 'pat', label: 'Pat', icon: Hand },
        { id: 'hug', label: 'Hug', icon: Heart },
      ],
    },
    { id: 'whisper', label: 'Whisper', icon: MessageCircle, disabled: isBlocked },
    ...groupOf({ id: 'group player', label: 'Player', icon: UserRound }, manage),
    ...groupOf({ id: 'group camp', label: 'Camp', icon: Tent }, camp),
    ...groupOf({ id: 'group moderation', label: 'Whole game', icon: Shield }, moderation),
    ...(gives ? [{ id: 'give' as const, label: 'Offer food', icon: Utensils, disabled: !hungry }] : []),
    // Last, so that all others have the same number either way
    ...(danced ? [{ id: 'dance' as const, label: 'Dance along', icon: Music, disabled: !dances }] : []),
  ];
  const pick = (interaction: Interaction) => {
    if (interaction === 'dance') session.danceAlong();
    else if (interaction === 'give') session.offerFood();
    else if (interaction === 'pat' || interaction === 'hug') session.touch(interaction);
    else if (!neighbor || !name) return;
    else if (interaction === 'friend') void askFriend(neighbor.id, name);
    else if (interaction === 'party') void inviteToParty({ id: neighbor.id, name });
    else if (interaction === 'mute') void setMuted(neighbor.id, name, !isMuted);
    else if (interaction === 'drop-camp-moderator') void dropCampModeratorHere(neighbor.id, name);
    else if (interaction === 'unblock') void unblockPlayer(neighbor.id, name);
    else if (isAsked(interaction)) useStore.setState({ asking: { about: interaction, id: neighbor.id, name } });
    else if (interaction !== 'whisper') {
      const measure = MEASURES.find((one) => interaction === `measure ${one}`);
      if (measure) useStore.setState({ asking: { about: 'measure', target: { player: neighbor.id }, name, measure } });
    } else writeTo(whispered(neighbor.id, name));
  };

  useKey('accept', () => (treat ? session.acceptFood() : session.touch('hug')), { on: waits || Boolean(treat) });

  return (
    <>
      {there &&
        createPortal(
          <div className='pointer-events-auto flex max-w-full animate-pop flex-col items-center gap-1'>
            {/* Someone is waiting for this, so it's one press away */}
            {(treat || waits) && (
              <Button
                className={cn('shadow-md', KEY_IN.pill)}
                onClick={() => (treat ? session.acceptFood() : session.touch('hug'))}
              >
                <ActionKey action='accept' button='east' />
                {treat ? <Utensils aria-hidden /> : <Heart aria-hidden />}
                {treat ? `Take ${treat}` : 'Hug'}
              </Button>
            )}
            <Button
              variant='secondary'
              className={cn('max-w-full bg-card shadow-md', KEY_IN.pill)}
              aria-label={`Interact with ${name}`}
              onClick={() => onOpenChange(true)}
            >
              <ActionKey action='interact' button='north' />
              <span className='truncate'>{name}</span>
            </Button>
          </div>,
          neighbor.slot,
        )}
      <Wheel
        label={`Interact with ${name}`}
        holdKey='interact'
        slices={slices}
        open={shown}
        available={there}
        onOpenChange={onOpenChange}
        onPick={pick}
      >
        <span className='max-w-20 truncate rounded-full bg-card/95 px-2.5 py-1 text-sm font-bold shadow-lg'>
          {name}
        </span>
      </Wheel>
    </>
  );
}
