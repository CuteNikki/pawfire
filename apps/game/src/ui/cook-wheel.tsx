import { Candy, Croissant, Ham, Sprout, Wheat, type LucideIcon } from 'lucide-react';
import { useEffect } from 'react';

import { FOODS, type Food } from '@campfire/shared';
import type { Session } from '@/session';
import { useStore } from '@/store';

import { Wheel } from './wheel';

const LOOKS: Record<Food, { label: string; icon: LucideIcon }> = {
  marshmallow: { label: 'Marshmallow', icon: Candy },
  bread: { label: 'Stick bread', icon: Croissant },
  sausage: { label: 'Sausage', icon: Ham },
  corn: { label: 'Corn', icon: Wheat },
  mushroom: { label: 'Mushrooms', icon: Sprout },
};

interface Props {
  session: Session;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

/** What there is to hold over the fire. */
export function CookWheel({ session, open, onOpenChange }: Props) {
  const isAtFire = useStore(({ offer }) => offer?.kind === 'cook');

  // They walked off
  useEffect(() => {
    if (open && !isAtFire) onOpenChange(false);
  }, [open, isAtFire, onOpenChange]);

  return (
    <Wheel
      label='Cook something'
      holdKey='offer'
      slices={FOODS.map((id) => ({ id, ...LOOKS[id] }))}
      open={open && isAtFire}
      available={isAtFire}
      onOpenChange={onOpenChange}
      onPick={(food) => session.cook(food)}
    />
  );
}
