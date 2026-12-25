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
  ShieldPlus,
  Tent,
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

import { MEASURES, outranks, type Measure } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { askFriend, ASKS, relationTo, unblockPlayer, whispered } from '@/friends';
import { isForInterface } from '@/game/controls';
import { setMuted } from '@/mutes';
import { inviteToParty, partyAsk } from '@/party';
import type { Session } from '@/session';
import { myRole, useStore, type Asking } from '@/store';

import { ActionKey } from './key';
import { groupOf, Wheel, type Entry, type Slice } from './wheel';

/** What is asked about once more, or needs a reason. */
type Asked = Exclude<Asking['about'], 'measure'>;
type Interaction =
  'give' | 'pat' | 'hug' | 'dance' | 'whisper' | 'friend' | 'party' | 'mute' | 'unblock' | Asked | `measure ${Measure}`;

const ASKED: readonly Interaction[] = ['block', 'report', 'send-out', 'keep-out', 'appoint'] satisfies Asked[];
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
  const isOwner = useStore(({ players, you }) => (you && players[you]?.isOwner) || false);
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
  /** For the owner of the camp, and for those who look after all of them. */
  const camp: Slice<Interaction>[] =
    isOwner && !theirs
      ? [
          { id: 'send-out', label: 'Send out', icon: DoorOpen },
          { id: 'keep-out', label: 'Keep out', icon: DoorClosed },
        ]
      : [];
  const moderation: Slice<Interaction>[] = outranks(role, theirs)
    ? [
        ...MEASURE_SLICES,
        ...(role === 'developer' && !theirs
          ? [{ id: 'appoint' as const, label: 'Pick as mod', icon: ShieldPlus }]
          : []),
      ]
    : [];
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
    ...groupOf({ id: 'group moderation', label: 'Moderate', icon: Shield }, moderation),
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
    else if (interaction === 'unblock') void unblockPlayer(neighbor.id, name);
    else if (isAsked(interaction)) useStore.setState({ asking: { about: interaction, id: neighbor.id, name } });
    else if (interaction !== 'whisper') {
      const measure = MEASURES.find((one) => interaction === `measure ${one}`);
      if (measure) useStore.setState({ asking: { about: 'measure', target: { player: neighbor.id }, name, measure } });
    } else useStore.setState({ whisperTo: { ...whispered(neighbor.id, name), write: true }, toParty: false });
  };

  useEffect(() => {
    if (!waits && !treat) return;
    const listeners = new AbortController();
    window.addEventListener(
      'keydown',
      (event) => {
        if (event.repeat || event.ctrlKey || event.metaKey || event.altKey || isForInterface(event)) return;
        if (event.code !== 'KeyR') return;
        if (treat) session.acceptFood();
        else session.touch('hug');
      },
      { signal: listeners.signal },
    );
    return () => listeners.abort();
  });

  return (
    <>
      {there &&
        createPortal(
          <div className='pointer-events-auto flex max-w-full animate-pop flex-col items-center gap-1'>
            {/* Someone is waiting for this, so it's one press away */}
            {(treat || waits) && (
              <Button
                className='rounded-full shadow-md'
                onClick={() => (treat ? session.acceptFood() : session.touch('hug'))}
              >
                <span className='text-foreground empty:hidden'>
                  <ActionKey name='R' button='east' />
                </span>
                {treat ? <Utensils aria-hidden /> : <Heart aria-hidden />}
                {treat ? `Take ${treat}` : 'Hug'}
              </Button>
            )}
            <Button
              variant='secondary'
              className='max-w-full rounded-full bg-card shadow-md'
              aria-label={`Interact with ${name}`}
              onClick={() => onOpenChange(true)}
            >
              <ActionKey name='E' button='north' />
              <span className='truncate'>{name}</span>
            </Button>
          </div>,
          neighbor.slot,
        )}
      <Wheel
        label={`Interact with ${name}`}
        holdKey='KeyE'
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
