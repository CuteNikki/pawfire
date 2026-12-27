import { cn } from 'cn';
import { useEffect, useState } from 'react';

import type { KeptOut } from '@campfire/shared';
import { letIn, readKeptOut, type CampAddress } from '@/camp-team';
import { Button } from '@/components/ui/button';

import { Problem } from './camps';
import { Nobody, Row } from './people';
import { ROW, Rows } from './rows';
import { useIsShown } from './shown';

/** Everyone who can't come to a camp, to let them in again. */
export function KeptOutList({ camp }: { camp: CampAddress }) {
  const [list, setList] = useState<KeptOut[] | null>(null);
  const [failed, setFailed] = useState(false);
  const take = (answer: KeptOut[] | null) => {
    setFailed(!answer);
    if (answer) setList(answer);
  };
  const isShown = useIsShown();
  useEffect(() => {
    if (isShown) void readKeptOut(camp).then(take);
  }, [camp, isShown]);

  return (
    <Rows
      list
      title='Kept out'
      about={
        <>
          <p className='text-sm text-muted-foreground'>
            Whoever bothers you here can be sent out: interact with them, or find them in the list of players.
          </p>
          <Problem>{failed ? "That didn't work. Check your connection and try again." : null}</Problem>
        </>
      }
    >
      {!list && (
        <li className={ROW}>
          <div className={cn('h-10 rounded-md bg-muted', !failed && 'animate-pulse')} />
        </li>
      )}
      {list?.length === 0 && <Nobody>Everyone can come.</Nobody>}
      {list?.map((one) => (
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
                void letIn(camp, one.id).then((worked) => (worked ? readKeptOut(camp).then(take) : setFailed(true)))
              }
            >
              Let in
            </Button>
          }
        />
      ))}
    </Rows>
  );
}
