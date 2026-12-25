import { useEffect, useState } from 'react';

import type { KeptOut } from '@campfire/shared';
import { Button } from '@/components/ui/button';
import { letIn, readKeptOut } from '@/moderation';

import { Problem } from './camps';
import { Row } from './people';

/** Everyone who can't come to the player's camp, to let them in again. */
export function KeptOutList() {
  const [list, setList] = useState<KeptOut[] | null>(null);
  const [failed, setFailed] = useState(false);
  const take = (answer: KeptOut[] | null) => {
    setFailed(!answer);
    if (answer) setList(answer);
  };
  useEffect(() => void readKeptOut().then(take), []);

  return (
    <div className='grid min-w-0 grid-cols-1 content-start gap-4 @lg:col-span-full'>
      <p className='text-sm text-muted-foreground'>
        Whoever bothers you here can be sent out: interact with them, or find them in the list of players.
      </p>
      <Problem>{failed ? "That didn't work. Check your connection and try again." : null}</Problem>
      {!list && !failed && <div className='h-10 animate-pulse rounded-md bg-muted' />}
      {list?.length === 0 && <p>Everyone can come.</p>}
      {list && list.length > 0 && (
        <ul className='grid grid-cols-1 gap-4'>
          {list.map((one) => (
            <Row
              key={one.id}
              one={one}
              {...(one.isGuest && { status: 'Guest, for a day' })}
              buttons={
                <Button
                  type='button'
                  variant='outline'
                  size='sm'
                  className='font-bold'
                  onClick={() =>
                    void letIn(one.id).then((worked) => (worked ? readKeptOut().then(take) : setFailed(true)))
                  }
                >
                  Let in
                </Button>
              }
            />
          ))}
        </ul>
      )}
    </div>
  );
}
