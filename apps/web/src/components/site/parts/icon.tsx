import 'server-only';

import { icons, type LucideProps } from 'lucide-react';

import type { Icon as Name } from '@/content/facts';

/** An icon by its name, for texts that only say which one. Never in the browser, which would get all of them. */
export function Icon({ name, ...props }: LucideProps & { name: Name }) {
  const One = icons[name];
  return <One aria-hidden {...props} />;
}
