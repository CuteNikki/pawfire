import { Ear, EyeOff, Feather } from 'lucide-react';

import type { Session } from '@/session';
import { myRole, useStore } from '@/store';

import { useKey } from './use-key';

/** Turns flying and being invisible on and off for those who look after the game, and shows them that it's on. */
export function Ghost({ session }: { session: Session }) {
  const isStaff = useStore((state) => myRole(state) !== null);
  const { hidden, flying } = useStore((state) => state.ghost);

  /** Whether they look into what someone says. Without that, nobody is heard while nobody sees them. */
  const listens = useStore(({ channels, account }) => account === 'signed-in' && channels.near?.listensOnly === true);

  useKey('fly', () => session.setFlying(!flying), { on: isStaff });
  useKey('hide', () => session.setHidden(!hidden), { on: isStaff });

  if (!hidden && !flying) return null;
  return (
    <output className='flex w-fit shrink-0 items-center gap-3 rounded-full bg-card px-4 py-2 text-sm font-bold whitespace-nowrap shadow-md'>
      {hidden && (
        <span className='flex items-center gap-1.5'>
          {listens ? <Ear aria-hidden className='size-4' /> : <EyeOff aria-hidden className='size-4' />}
          {listens ? 'Listening unseen' : 'Nobody sees you'}
        </span>
      )}
      {flying && (
        <span className='flex items-center gap-1.5'>
          <Feather aria-hidden className='size-4' />
          Flying
        </span>
      )}
    </output>
  );
}
