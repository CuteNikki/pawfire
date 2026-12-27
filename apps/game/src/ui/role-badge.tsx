import { Shield, ShieldCheck, Tent } from 'lucide-react';

import type { Role } from '@campfire/shared';

export const GAME_MODERATOR: Role = 'moderator';

const ROLES = {
  moderator: { name: 'Game moderator, for the whole game', icon: Shield },
  developer: { name: 'Developer, for the whole game', icon: ShieldCheck },
};

/** Shows who really looks after the whole game, as anyone can call themselves that: a light shield in a filled circle. */
export function RoleBadge({ role }: { role: Role | null }) {
  if (!role) return null;
  const { name, icon: Icon } = ROLES[role];
  return (
    <span
      title={name}
      className='flex size-5 shrink-0 items-center justify-center rounded-full bg-(--name-blue) text-card'
    >
      <Icon aria-hidden className='size-3.5' strokeWidth={2.5} />
      <span className='sr-only'>{name}</span>
    </span>
  );
}

const CAMP_MODERATOR = 'Camp moderator, only at this camp';

/** Shows whom the owner of this camp has picked to help with it: a green tent, which is nothing like the shield. */
export const CampModeratorBadge = () => (
  <span title={CAMP_MODERATOR} className='shrink-0 text-(--name-green)'>
    <Tent aria-hidden className='size-4' strokeWidth={2.5} />
    <span className='sr-only'>{CAMP_MODERATOR}</span>
  </span>
);
