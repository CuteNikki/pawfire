import { ChessKnight, Crown, Grip, TicTacToe, type LucideIcon } from 'lucide-react';
import { useEffect } from 'react';

import { GAME_NAMES, GAMES, type GameName } from '@campfire/shared';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Wheel } from './wheel';

const ICONS: Record<GameName, LucideIcon> = {
  ticTacToe: TicTacToe,
  connectFour: Grip,
  checkers: Crown,
  chess: ChessKnight,
};

interface Props {
  session: Session;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

/** What there is to play: at a table where nobody waits yet, or next at the one where the player sits. */
export function GameWheel({ session, open, onOpenChange }: Props) {
  const isFree = useStore(({ offer }) => offer?.kind === 'play' && !offer.seat?.other);
  const isBetween = useStore(({ board }) => board !== null && board.turn === null);
  const available = isFree || isBetween;

  // They walked off, or the game has begun
  useEffect(() => {
    if (open && !available) onOpenChange(false);
  }, [open, available, onOpenChange]);

  return (
    <Wheel
      label='Play a game'
      holdKey={isBetween ? 'interact' : 'offer'}
      slices={GAMES.map((id) => ({ id, label: GAME_NAMES[id], icon: ICONS[id] }))}
      open={open && available}
      available={available}
      onOpenChange={onOpenChange}
      onPick={(game) => session.playGame(game)}
    />
  );
}
