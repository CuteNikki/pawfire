import { Dices } from 'lucide-react';

import { randomLook } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { setLook } from '@/store';

export function SurpriseButton() {
  return (
    <Button type='button' variant='outline' className='font-bold' onClick={() => setLook(randomLook())}>
      <Dices />
      Surprise me
    </Button>
  );
}
