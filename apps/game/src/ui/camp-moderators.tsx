import { cn } from 'cn';
import { useEffect, useState } from 'react';

import { MOST_CAMP_MODERATORS, type CampModerator } from '@campfire/shared';
import { OWN_CAMP, readCampModerators, type CampAddress } from '@/camp-team';
import { Button } from '@/components/ui/button';
import { campRank, useStore } from '@/store';

import { Problem } from './camps';
import { Nobody, Row } from './people';
import { CampModeratorBadge } from './role-badge';
import { ROW, Rows } from './rows';
import { useIsShown } from './shown';

/** Everyone at the camp whom its owner could pick. */
function Here() {
  const players = useStore((state) => state.players);
  const you = useStore((state) => state.you);
  const others = Object.entries(players)
    .filter(([id, { isOwner, isCampModerator }]) => id !== you && !isOwner && !isCampModerator)
    .toSorted(([, one], [, two]) => one.name.localeCompare(two.name));
  if (!others.length) return <Nobody>Nobody else is here right now whom you could pick.</Nobody>;
  return others.map(([id, { name, portrait }]) => (
    <Row
      key={id}
      one={{ name, look: null, portrait }}
      buttons={
        <Button
          type='button'
          variant='outline'
          size='sm'
          className='font-bold'
          onClick={() => useStore.setState({ asking: { about: 'camp-moderator', id, name } })}
        >
          Pick
        </Button>
      }
    />
  ));
}

/** Whom the owner has picked to help with this camp only. `isHere` is whether the player is at it. */
export function CampModerators({ camp, name, isHere }: { camp: CampAddress; name: string; isHere: boolean }) {
  const isOwner = camp === OWN_CAMP;
  /** What changes about those who are here, to read the list again then. */
  const here = useStore(
    ({ players }) => Object.values(players).filter(({ isCampModerator }) => isCampModerator).length,
  );
  const helps = useStore((state) => isHere && campRank(state) === 'camp-moderator');
  const [list, setList] = useState<CampModerator[] | null>(null);
  const [failed, setFailed] = useState(false);
  const take = (answer: CampModerator[] | null) => {
    setFailed(!answer);
    if (answer) setList(answer);
  };
  const isShown = useIsShown();
  const isAsking = useStore((state) => state.asking !== null);
  useEffect(() => {
    if (isShown && !isAsking) void readCampModerators(camp).then(take);
  }, [camp, here, isShown, isAsking]);

  return (
    <>
      <Rows
        list
        title={`Camp moderators of ${name}`}
        about={
          <>
            <p className='text-sm text-muted-foreground'>
              Only at this camp, they send visitors out and change its name, tags, time, weather and season.
              {isOwner && ` You can pick up to ${MOST_CAMP_MODERATORS}, with an account.`}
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
        {list?.length === 0 && <Nobody>None yet.</Nobody>}
        {list?.map((one) => (
          <Row
            key={one.id}
            one={one}
            mark={<CampModeratorBadge />}
            {...(isOwner && {
              buttons: (
                <Button
                  type='button'
                  variant='outline'
                  size='sm'
                  className='font-bold'
                  aria-label={`Remove ${one.name} as a camp moderator`}
                  onClick={() =>
                    useStore.setState({
                      asking: { about: 'drop-camp-moderator', id: one.id, name: one.name, camp: name },
                    })
                  }
                >
                  Remove
                </Button>
              ),
            })}
          />
        ))}
      </Rows>
      {isOwner && isHere && (
        <Rows list title='Pick a camp moderator'>
          <Here />
        </Rows>
      )}
      {isOwner && !isHere && (
        <p className='text-sm text-muted-foreground @lg:col-span-full'>
          To pick someone, join your camp while they are there. You find them here then.
        </p>
      )}
      {helps && (
        <Button
          type='button'
          variant='outline'
          className='font-bold @lg:col-span-full'
          onClick={() => useStore.setState({ asking: { about: 'stop-helping', id: camp, name } })}
        >
          Stop being a camp moderator here
        </Button>
      )}
    </>
  );
}
