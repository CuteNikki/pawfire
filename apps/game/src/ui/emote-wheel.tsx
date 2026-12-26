import {
  Angry,
  Armchair,
  ArrowUpDown,
  BedSingle,
  Check,
  CircleQuestionMark,
  CloudRain,
  Disc3,
  Flower2,
  Footprints,
  Hand,
  Heart,
  HeartPulse,
  Laugh,
  Moon,
  MoonStar,
  MoveHorizontal,
  Music,
  PartyPopper,
  PersonStanding,
  Shuffle,
  Smile,
  Sparkles,
  Theater,
  Tornado,
  X,
  Zap,
  type LucideIcon,
} from 'lucide-react';

import { isLasting, isLying, type DanceMove, type Emote, type PickedEmote } from '@campfire/shared';

import { Wheel, WheelButton, type Group, type Slice } from './wheel';

type Pick = PickedEmote | `dance ${DanceMove}`;

const slice = (id: Pick, label: string, icon: LucideIcon): Slice<Pick> => ({ id, label, icon });

/** What the first ones do is a flick straight up, twice. */
const GROUPS: readonly Group<Pick>[] = [
  {
    id: 'group say',
    label: 'Say',
    icon: Hand,
    slices: [
      slice('wave', 'Wave', Hand),
      slice('yes', 'Yes', Check),
      slice('no', 'No', X),
      slice('shrug', 'Shrug', CircleQuestionMark),
      slice('bow', 'Bow', Theater),
      slice('kiss', 'Blow a kiss', Heart),
    ],
  },
  {
    id: 'group feel',
    label: 'Feel',
    icon: Smile,
    slices: [
      slice('cheer', 'Cheer', PartyPopper),
      slice('laugh', 'Laugh', Laugh),
      slice('love', 'Love', HeartPulse),
      slice('shy', 'Shy', Flower2),
      slice('gasp', 'Gasp', Zap),
      slice('cry', 'Cry', CloudRain),
      slice('grumpy', 'Grumpy', Angry),
    ],
  },
  {
    id: 'group dance',
    label: 'Dance',
    icon: Music,
    slices: [
      slice('dance', 'Mix', Shuffle),
      slice('dance sidestep', 'Sidestep', Footprints),
      slice('dance groove', 'Groove', Music),
      slice('dance kick', 'Kicks', Sparkles),
      slice('dance arms', 'Paws up', ArrowUpDown),
      slice('dance disco', 'Disco', Disc3),
      slice('dance hips', 'Hips', MoveHorizontal),
      slice('dance twist', 'Twist', Tornado),
    ],
  },
  {
    id: 'group rest',
    label: 'Rest',
    icon: Moon,
    slices: [
      slice('sit', 'Sit', Armchair),
      slice('lie', 'Lie down', BedSingle),
      slice('sleep', 'Sleep', MoonStar),
      slice('stretch', 'Stretch', PersonStanding),
    ],
  },
];

/** What picking an emote does instead, for someone who's sitting or lying. */
function labelNow(emote: Pick, current: Emote | null) {
  if (emote === 'lie' && isLying(current)) return 'Roll over';
  if (emote === 'sleep' && current === 'sleep') return 'Wake up';
  if (emote === 'sit' && isLying(current)) return 'Sit up';
  if (emote === 'sit' && current === 'sit') return 'Stand up';
  return null;
}

interface Props {
  open: boolean;
  /** What the player is doing already, which can be ended here. */
  current: Emote | null;
  onOpenChange: (open: boolean) => void;
  onPick: (emote: PickedEmote, move?: DanceMove) => void;
  onStop: () => void;
}

/** What a cat can do on its own. */
export function EmoteWheel({ open, current, onOpenChange, onPick, onStop }: Props) {
  return (
    <Wheel
      label='Emotes'
      holdKey='emotes'
      slices={GROUPS.map((group) => ({
        ...group,
        slices: group.slices.map((slice) => ({ ...slice, label: labelNow(slice.id, current) ?? slice.label })),
      }))}
      open={open}
      onOpenChange={onOpenChange}
      onPick={(id) => {
        const [emote, move] = id.split(' ') as [PickedEmote, DanceMove?];
        onPick(emote, move);
      }}
      onPickMiddle={isLasting(current) ? onStop : undefined}
    >
      {isLasting(current) && (
        <WheelButton
          label='Stop'
          icon={X}
          onClick={() => {
            onStop();
            onOpenChange(false);
          }}
        />
      )}
    </Wheel>
  );
}
