import { useEffect, useRef, useState } from 'react';

import { changeSky, type CampDetails as Details, type OwnCamp as Own, type SkyChange } from '@campfire/shared';
import { OWN_CAMP } from '@/camp-team';
import { changeOwnCamp, readOwnCamp, type Target } from '@/camps';
import { Button } from '@/components/ui/button';

import { CampDetails } from './camp-details';
import { CampModerators } from './camp-moderators';
import { Invite } from './camp-page';
import { SkySettings } from './camp-settings';
import { NewCamp, Problem, targetOf, useBusy } from './camps';
import { CampHistory } from './history';
import { IslandPicker } from './island-picker';
import { KeptOutList } from './kept-out';
import { Panels } from './panels';

/** The player's own camp, to change it or go there, or to make one. */
export function OwnCamp({ onJoin }: { onJoin: (target: Target | null) => void }) {
  const busy = useBusy();
  /** Null if they have none, and undefined until that's known. */
  const [own, setOwn] = useState<Own | null>();
  /** What to add to this computer's clock for the server's, in ms. */
  const [ahead, setAhead] = useState(0);
  const [failed, setFailed] = useState(false);
  /** One change after the other, in the order they were made. */
  const line = useRef(Promise.resolve());
  const now = () => Date.now() + ahead;

  const take = (answer: Own | null | 'unreachable') => {
    if (answer === 'unreachable') {
      setFailed(true);
      return;
    }
    if (answer) setAhead(answer.now - Date.now());
    setOwn(answer);
  };
  useEffect(() => void readOwnCamp().then(take), []);

  const send = (details: Details | undefined, changes: SkyChange[]) => {
    line.current = line.current.then(async () => {
      const worked = await changeOwnCamp(details, changes);
      setFailed(!worked);
      if (!worked) take(await readOwnCamp());
    });
  };

  const problem = <Problem>{failed ? "That didn't work. Check your connection and try again." : null}</Problem>;
  if (own === null) return <NewCamp onMade={onJoin} />;
  if (!own) return failed ? problem : <div className='min-h-0 flex-1 animate-pulse rounded-lg bg-muted' />;
  const { camp, sky, hasTeam } = own;
  const change = ({ name, isPublic, accountsOnly, voice, size, tags, island, seed }: Details) => {
    const details = { name, isPublic, accountsOnly, voice, size, tags, island, seed };
    setOwn((before) => before && { ...before, camp: { ...before.camp, ...details } });
    send(details, []);
  };
  return (
    <>
      <Panels
        panels={[
          {
            name: 'Camp',
            content: (
              <>
                {camp.code && <Invite code={camp.code} />}
                <CampDetails details={camp} onChange={change} />
              </>
            ),
          },
          {
            name: 'Island',
            content: (
              <IslandPicker
                key={`${camp.island} ${camp.seed}`}
                picked={camp}
                onChange={(picked) => change({ ...camp, ...picked })}
              />
            ),
          },
          {
            name: 'Time and weather',
            short: 'Weather',
            content: (
              <SkySettings
                sky={sky}
                now={now}
                patient
                onChange={(change) => {
                  setOwn((before) => before && { ...before, sky: changeSky(before.sky, change, now(), new Date()) });
                  send(undefined, [change]);
                }}
              >
                This is for everyone at the camp, right away.
              </SkySettings>
            ),
          },
          {
            name: 'People',
            content: (
              <>
                {hasTeam && <CampModerators camp={OWN_CAMP} name={camp.name} isHere={false} />}
                <KeptOutList camp={OWN_CAMP} />
              </>
            ),
          },
          ...(hasTeam ? [{ name: 'History', content: <CampHistory camp={OWN_CAMP} /> }] : []),
        ]}
      />
      {problem}
      <Button
        type='button'
        size='lg'
        className='mt-auto shrink-0 px-4 font-bold'
        disabled={busy}
        onClick={() => onJoin(targetOf(camp))}
      >
        <span className='truncate'>Join {camp.name}</span>
      </Button>
    </>
  );
}
