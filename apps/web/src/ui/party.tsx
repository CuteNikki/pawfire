import { Crown } from 'lucide-react';
import { useEffect, useState } from 'react';

import { PARTY_SIZE, type Party, type PartyMember, type PublicParty } from '@campfire/shared';
import type { Target } from '@/camps';
import { Button } from '@/components/ui/button';
import {
  callParty,
  createParty,
  declineParty,
  endParty,
  isLeader,
  joinParty,
  leaveParty,
  partyOthers,
  promote,
  readPublicParties,
  removeFromParty,
  setComesAlong,
  setPublic,
} from '@/party';
import { useStore } from '@/store';

import { SignInFirst } from './account';
import { Problem, useBusy } from './camps';
import { Toggle } from './options';
import { MoreButton, Row, Section, type Run } from './people';
import { Scrolling } from './settings';
import { Sure } from './sure';

/** How often public parties are read again while they show, in ms. */
const REFRESH = 5000;

/** Where someone in the party is. */
export const whereIs = ({ isOnline, player, camp }: PartyMember) => {
  if (!isOnline) return 'Away for a moment';
  if (player) return 'Here with you';
  // A private one, or they don't want it seen
  return camp ? `At ${camp.name}` : 'At another camp';
};

function MemberRow({
  member,
  run,
  onJoin,
}: {
  member: PartyMember;
  run: Run;
  onJoin: (target: Target | null) => void;
}) {
  const { id, name, player, camp } = member;
  const leads = useStore(({ party }) => party?.leader === id);
  const isYou = useStore(({ party }) => party?.you === id);
  const canDecide = useStore(isLeader) && !isYou;
  const busy = useBusy();
  const [open, setOpen] = useState(false);
  return (
    <Row
      one={member}
      status={isYou ? 'You' : whereIs(member)}
      mark={
        leads && (
          <span title='Leads the party' className='shrink-0 text-primary'>
            <Crown aria-hidden className='size-4' />
            <span className='sr-only'>Leads the party</span>
          </span>
        )
      }
      buttons={
        <>
          {!isYou && !player && camp && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              disabled={busy}
              onClick={() => onJoin(camp.code === null ? null : { code: camp.code, name: camp.name })}
            >
              Join
            </Button>
          )}
          {canDecide && <MoreButton name={name} open={open} onClick={() => setOpen(!open)} />}
        </>
      }
    >
      {open && canDecide && (
        <div className='grid grid-cols-2 gap-2'>
          <Button
            type='button'
            variant='outline'
            size='sm'
            className='font-bold'
            onClick={() => {
              setOpen(false);
              run(promote(member));
            }}
          >
            Make leader
          </Button>
          <Button
            type='button'
            variant='outline'
            size='sm'
            className='font-bold'
            onClick={() => run(removeFromParty(member))}
          >
            Remove
          </Button>
        </div>
      )}
    </Row>
  );
}

/** The parties that anyone can join. */
function PublicParties({ run }: { run: Run }) {
  const [parties, setParties] = useState<PublicParty[] | null>(null);

  useEffect(() => {
    let isOpen = true;
    const read = () =>
      void readPublicParties().then((there) => {
        if (isOpen && there) setParties(there);
      });
    read();
    const timer = setInterval(read, REFRESH);
    return () => {
      isOpen = false;
      clearInterval(timer);
    };
  }, []);

  return (
    <section className='grid grid-cols-1 gap-3'>
      <h3 className='text-sm font-bold'>Public parties</h3>
      {parties?.length ? (
        <ul className='grid grid-cols-1 gap-4'>
          {parties.map((party) => (
            <Row
              key={party.id}
              one={party}
              status={`${party.size} of ${PARTY_SIZE}`}
              buttons={
                <Button
                  type='button'
                  variant='outline'
                  size='sm'
                  className='font-bold'
                  onClick={() => run(joinParty(party))}
                >
                  Join party
                </Button>
              }
            />
          ))}
        </ul>
      ) : (
        <p className='text-sm text-muted-foreground'>{parties ? 'There are none right now.' : 'Looking for some...'}</p>
      )}
    </section>
  );
}

/** Everything about the party the player is in. */
function OwnParty({ party, run, onJoin }: { party: Party; run: Run; onJoin: (target: Target | null) => void }) {
  const leads = isLeader({ party });
  const others = partyOthers({ party });
  const leader = party.members.find(({ id }) => id === party.leader);
  const [ending, setEnding] = useState(false);

  return (
    <>
      <Section title={`${party.members.length} of ${PARTY_SIZE}`}>
        {party.members.map((member) => (
          <MemberRow key={member.id} member={member} run={run} onJoin={onJoin} />
        ))}
      </Section>
      {party.waiting.length > 0 && (
        <p className='text-sm wrap-anywhere text-muted-foreground'>
          Waiting for {party.waiting.map(({ name }) => name).join(', ')}
        </p>
      )}
      {!others.length && !party.waiting.length && (
        <p className='text-sm text-muted-foreground'>
          Invite friends under Friends, or anyone at this camp in the list of players.
        </p>
      )}
      <div className='grid grid-cols-1 gap-4'>
        {leads ? (
          <>
            <Toggle label='Anyone can join' value={party.isPublic} onChange={(on) => run(setPublic(on))} />
            <p className='text-sm text-muted-foreground'>
              Everyone comes along when you go to another camp, also to private ones.
            </p>
          </>
        ) : (
          <Toggle
            label={`Go along with ${leader?.name}`}
            value={party.comesAlong}
            onChange={(on) => run(setComesAlong(on))}
          />
        )}
      </div>
      {ending ? (
        <Sure
          question='End the party for everyone?'
          action='End party'
          onYes={() => {
            setEnding(false);
            run(endParty());
          }}
          onNo={() => setEnding(false)}
        />
      ) : (
        <div className='grid grid-cols-2 gap-2 *:first:nth-last-[odd]:col-span-full'>
          {leads && others.some(({ isOnline, player }) => isOnline && !player) && (
            <Button type='button' size='sm' className='font-bold' onClick={() => run(callParty())}>
              Bring everyone
            </Button>
          )}
          <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => run(leaveParty())}>
            Leave party
          </Button>
          {leads && others.length > 0 && (
            <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => setEnding(true)}>
              End party
            </Button>
          )}
        </div>
      )}
    </>
  );
}

/** Those who stay together wherever they go, or the parties there are to join. */
export function PartyPage({ onJoin }: { onJoin: (target: Target | null) => void }) {
  const isSignedIn = useStore((state) => state.account === 'signed-in');
  const party = useStore((state) => state.party);
  const invites = useStore((state) => state.partyInvites);
  const error = useStore((state) => state.error);
  const [failed, setFailed] = useState(false);
  if (!isSignedIn) return <SignInFirst>Sign in to stay together with others, at whichever camp you are.</SignInFirst>;

  const run: Run = (action) => {
    setFailed(false);
    void action.then((worked) => setFailed(!worked));
  };
  return (
    <Scrolling>
      <div className='grid min-w-0 grid-cols-1 content-start gap-6'>
        <Problem>{failed ? "That didn't work. Try again in a moment." : error}</Problem>
        <Section title='Invite you to their party'>
          {invites.map((invite) => (
            <Row key={invite.id} one={invite}>
              <div className='grid grid-cols-2 gap-2'>
                <Button type='button' size='sm' className='font-bold' onClick={() => run(joinParty(invite))}>
                  Join party
                </Button>
                <Button
                  type='button'
                  variant='outline'
                  size='sm'
                  className='font-bold'
                  onClick={() => run(declineParty(invite))}
                >
                  Decline
                </Button>
              </div>
            </Row>
          ))}
        </Section>
        {party ? (
          <OwnParty party={party} run={run} onJoin={onJoin} />
        ) : (
          <>
            <div className='grid grid-cols-1 gap-4'>
              <p>Stay together at any camp, and talk to each other wherever you are.</p>
              <Button type='button' size='lg' className='font-bold' onClick={() => run(createParty())}>
                Create a party
              </Button>
            </div>
            <PublicParties run={run} />
          </>
        )}
      </div>
    </Scrolling>
  );
}
