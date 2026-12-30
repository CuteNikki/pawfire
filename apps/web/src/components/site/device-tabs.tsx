'use client';

import { useState, type ReactNode } from 'react';

import { Tabs } from '@/components/ui/tabs';
import { useMedia } from '@/lib/use-media';

/** Tabs that open with what the visitor holds, `phone` or `keyboard`, until they pick one: `data-picked` says whether they have. */
export function DeviceTabs({ children }: { children: ReactNode }) {
  const [picked, setPicked] = useState('');
  const isTouched = useMedia('(pointer: coarse)');
  return (
    <Tabs
      value={picked || (isTouched ? 'phone' : 'keyboard')}
      onValueChange={setPicked}
      data-picked={picked !== ''}
      className='group/tabs'
    >
      {children}
    </Tabs>
  );
}
