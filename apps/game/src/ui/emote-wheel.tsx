import { Armchair, BedSingle, Hand, Laugh, Music, PartyPopper, X, type LucideIcon } from 'lucide-react';

import { EMOTES, isLasting, isLying, type Emote, type PickedEmote } from '@campfire/shared';

import { Wheel, WheelButton } from './wheel';

const LOOKS: Record<PickedEmote, { label: string; icon: LucideIcon }> = {
  wave: { label: 'Wave', icon: Hand },
  cheer: { label: 'Cheer', icon: PartyPopper },
  laugh: { label: 'Laugh', icon: Laugh },
  dance: { label: 'Dance', icon: Music },
  sit: { label: 'Sit', icon: Armchair },
  lie: { label: 'Lie down', icon: BedSingle },
};

/** What picking an emote does instead, for someone who's sitting, lying or dancing. */
function labelNow(emote: PickedEmote, current: Emote | null) {
  if (emote === 'lie' && isLying(current)) return 'Roll over';
  if (emote === 'sit' && isLying(current)) return 'Sit up';
  if (emote === 'sit' && current === 'sit') return 'Stand up';
  return null;
}

interface Props {
  open: boolean;
  /** What the player is doing already, which can be ended here. */
  current: Emote | null;
  onOpenChange: (open: boolean) => void;
  onPick: (emote: PickedEmote) => void;
  onStop: () => void;
}

/** What a cat can do on its own. */
export function EmoteWheel({ open, current, onOpenChange, onPick, onStop }: Props) {
  return (
    <Wheel
      label='Emotes'
      holdKey='KeyQ'
      slices={EMOTES.map((id) => ({ ...LOOKS[id], id, label: labelNow(id, current) ?? LOOKS[id].label }))}
      open={open}
      onOpenChange={onOpenChange}
      onPick={onPick}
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
