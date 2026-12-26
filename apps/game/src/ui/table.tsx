import { cn } from 'cn';
import { useEffect, useState } from 'react';

import { GAME_NAMES, PROMOTIONS, type Promotion } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import type { AtBoard } from '@/game/at-table';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { ActionKey, KEY_IN } from './key';
import { useKey } from './use-key';

const PIECES: Record<Promotion, string> = { q: 'Queen', r: 'Rook', b: 'Bishop', n: 'Knight' };

/** From when on it shows how much time is left for a move, in seconds. */
const HURRY = 30;

/** How long it asks whether they really want to give up, in ms. */
const ASKED_FOR = 4000;

/** How many seconds are left until then, once there aren't many. */
function useHurry(session: Session, until: number | null) {
  const [left, setLeft] = useState<number | null>(null);
  useEffect(() => {
    if (until === null) return;
    const look = () => {
      const seconds = Math.ceil((until - session.now) / 1000);
      setLeft(seconds <= HURRY ? Math.max(0, seconds) : null);
    };
    look();
    const timer = setInterval(look, 250);
    return () => clearInterval(timer);
  }, [session, until]);
  return until === null ? null : left;
}

/** What's going on, in a few words. */
function describe({ turn, outcome, check, wants, other, game }: AtBoard, name: string | undefined) {
  if (outcome) {
    const { result, how } = outcome;
    const who = name ?? 'The other one';
    if (wants.theirs)
      return `${who} wants to play ${wants.theirs === game ? 'again' : GAME_NAMES[wants.theirs].toLowerCase()}`;
    if (result === 'draw') return "It's a draw";
    if (result === 'won')
      return {
        played: 'You won!',
        gaveUp: `${who} gave up, you won`,
        left: 'They left, you won',
        slow: 'They took too long, you won',
      }[how];
    return how === 'gaveUp' ? 'You gave up' : `${who} won`;
  }
  if (!turn) return `${GAME_NAMES[game]}: waiting for someone to join`;
  if (other !== null && name === undefined) return 'Waiting for them to come back';
  const danger = check ? ', check!' : '';
  return turn === 'mine' ? `Your turn${danger}` : `${name}'s turn${danger}`;
}

interface Props {
  session: Session;
  hidden: boolean;
  /** Opens the wheel with all of the games. */
  onGames: () => void;
}

/** What goes on at the table the player sits at, and what they can do besides playing. */
export function TablePanel({ session, hidden, onGames }: Props) {
  const board = useStore((state) => state.board);
  const name = useStore(({ players }) => players[board?.other ?? '']?.name);
  const left = useHurry(session, board?.turn ? board.until : null);
  const [isAsked, setAsked] = useState(false);
  const isOn = board !== null && board.turn !== null;
  if (!isOn && isAsked) setAsked(false);

  // Whoever doesn't answer goes on
  useEffect(() => {
    if (!isAsked) return;
    const timer = setTimeout(() => setAsked(false), ASKED_FOR);
    return () => clearTimeout(timer);
  }, [isAsked]);

  const giveUp = () => (isAsked ? session.giveUp() : setAsked(true));
  useKey('interact', giveUp, { on: isOn && !hidden });

  if (!board) return null;
  const { promotes, outcome, other, wants, looks, game } = board;
  /** What they'd play next, and whether they have said so already. */
  const next = wants.theirs ?? wants.mine ?? game;
  const isWaiting = wants.mine === next;
  return (
    <section
      aria-label={GAME_NAMES[game]}
      className={`pointer-events-auto absolute inset-x-4 bottom-4 mx-auto grid w-fit max-w-full gap-2 rounded-2xl bg-card p-3 text-center shadow-md ${hidden ? 'invisible' : ''}`}
    >
      <output className='text-sm font-bold text-balance'>
        {promotes ? 'What does your pawn become?' : describe(board, name)}
        {left !== null && <span className='text-destructive tabular-nums'> {left}s</span>}
      </output>
      <div className='flex flex-wrap justify-center gap-2'>
        {promotes ? (
          PROMOTIONS.map((piece) => (
            <Button
              key={piece}
              size='sm'
              variant={piece === promotes ? 'default' : 'secondary'}
              className='font-bold'
              onClick={() => session.promote(piece)}
            >
              {PIECES[piece]}
            </Button>
          ))
        ) : isOn ? (
          <>
            <Button
              size='sm'
              variant='secondary'
              className={cn('font-bold', KEY_IN.button)}
              onClick={() => session.nextAtTable()}
            >
              <ActionKey action='offer' button='west' />
              {looks === 'board' ? 'Look around' : 'Back to the board'}
            </Button>
            <Button
              size='sm'
              variant={isAsked ? 'destructive' : 'secondary'}
              className={cn('font-bold', KEY_IN.button)}
              onClick={giveUp}
            >
              <ActionKey action='interact' button='north' />
              {isAsked ? 'Sure?' : 'Give up'}
            </Button>
          </>
        ) : (
          <>
            {outcome && other !== null && (
              <Button
                size='sm'
                className={cn('font-bold', KEY_IN.button)}
                disabled={isWaiting}
                onClick={() => session.nextAtTable()}
              >
                <ActionKey action='offer' button='west' />
                {isWaiting
                  ? `Waiting for ${name ?? 'them'}`
                  : next === game
                    ? 'Play again'
                    : `Play ${GAME_NAMES[next].toLowerCase()}`}
              </Button>
            )}
            <Button size='sm' variant='secondary' className={cn('font-bold', KEY_IN.button)} onClick={onGames}>
              <ActionKey action='interact' button='north' />
              Other games
            </Button>
            <Button
              size='sm'
              variant='secondary'
              className={cn('font-bold', KEY_IN.button)}
              onClick={() => session.getUp()}
            >
              <ActionKey action='jump' button='south' />
              Get up
            </Button>
          </>
        )}
      </div>
    </section>
  );
}
