import { cn } from 'cn';
import { useEffect, useRef } from 'react';

import type { PartyMember } from '@campfire/shared';
import { MicrophoneMeter } from '@/game/microphone';
import { partyOthers } from '@/party';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Picture } from './picture';

/** How often it looks who talks, in ms. */
const STEP = 100;

function Member({ session, member: { id, name, look, isOnline } }: { session: Session; member: PartyMember }) {
  const row = useRef<HTMLLIElement>(null);

  useEffect(() => {
    const meter = new MicrophoneMeter();
    row.current?.prepend(meter.element);
    const timer = setInterval(() => meter.show(session.voice.heardInParty(id)), STEP);
    return () => {
      clearInterval(timer);
      meter.element.remove();
    };
  }, [session, id]);

  return (
    <li
      ref={row}
      className='flex max-w-full items-center gap-1 [&>.player-microphone]:size-7 [&>.player-microphone]:shrink-0 [&>.player-microphone_svg]:size-4'
    >
      <span
        className={cn(
          'flex min-w-0 items-center gap-1.5 rounded-full bg-tag/75 py-0.5 pr-0.5 pl-2.5 text-sm font-bold text-tag-foreground transition-opacity touch:max-sm:pl-0.5',
          !isOnline && 'opacity-50',
        )}
      >
        {/* On phones there's chat next to it */}
        <span className='truncate touch:max-sm:sr-only'>{name}</span>
        <span className='size-6 shrink-0 overflow-hidden rounded-full bg-accent'>
          <Picture look={look} />
        </span>
      </span>
    </li>
  );
}

/** Who else is in the party, and who of them talks, as they may be anywhere. */
export function PartyList({ session }: { session: Session }) {
  const party = useStore((state) => state.party);
  const others = partyOthers({ party });
  if (!others.length) return null;
  return (
    <ul aria-label='Your party' className='flex max-w-40 flex-col items-end gap-1 self-end'>
      {others.map((member) => (
        <Member key={member.id} session={session} member={member} />
      ))}
    </ul>
  );
}
