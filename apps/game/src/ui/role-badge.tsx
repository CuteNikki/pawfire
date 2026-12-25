import { Shield, ShieldCheck } from 'lucide-react';

import type { Role } from '@campfire/shared';

const ROLES = {
  moderator: { name: 'Moderator', icon: Shield },
  developer: { name: 'Developer', icon: ShieldCheck },
};

/** Shows who really looks after the game, as anyone can call themselves that. */
export function RoleBadge({ role }: { role: Role | null }) {
  if (!role) return null;
  const { name, icon: Icon } = ROLES[role];
  return (
    <span title={name} className='shrink-0 text-primary'>
      <Icon aria-hidden className='size-4' />
      <span className='sr-only'>{name}</span>
    </span>
  );
}
