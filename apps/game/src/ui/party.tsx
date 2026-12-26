import { Crown } from 'lucide-react';
import { useEffect, useState } from 'react';

import {
  cleanText,
  MAX_NAME_LENGTH,
  PARTY_SIZE,
  type Party,
  type PartyInvite,
  type PartyMember,
  type PublicParty,
} from '@campfire/shared';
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
import { isInMenu, useStore, writeTo } from '@/store';

import { Problem, useBusy, useWrong } from './camps';
import { MoreButton, Nobody, Row, Section, type Run } from './people';
import { PlayerVolume } from './player-volume';
import { Rows, SwitchRow } from './rows';
import { Scrolling } from './settings';
import { Sure } from './sure';

/** How often public parties are read again while they show, in ms. */
const REFRESH = 5000;

/** Where someone in the party is. */
export const whereIs = ({ isOnline, inMenu, player, camp }: PartyMember) => {
  if (!isOnline) return 'Away for a moment';
  if (inMenu) return 'In the menu';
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
  const hasVoice = useStore(({ channels }) => channels.party !== null) && !isYou;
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
          {(canDecide || hasVoice) && <MoreButton name={name} open={open} onClick={() => setOpen(!open)} />}
        </>
      }
    >
      {open && hasVoice && <PlayerVolume id={id} name={name} />}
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
    <Rows list title='Public parties'>
      {parties?.length ? (
        parties.map((party) => (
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
        ))
      ) : (
        <Nobody>{parties ? 'There are none right now.' : 'Looking for some...'}</Nobody>
      )}
    </Rows>
  );
}

/** Everything about the party the player is in. */
function OwnParty({
  party,
  run,
  onJoin,
  onWrite,
}: {
  party: Party;
  run: Run;
  onJoin: (target: Target | null) => void;
  onWrite: () => void;
}) {
  const leads = isLeader({ party });
  const others = partyOthers({ party });
  const leader = party.members.find(({ id }) => id === party.leader);
  const [ending, setEnding] = useState(false);
  const inMenu = useStore(isInMenu);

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
          {inMenu
            ? 'Invite friends who are online under Friends, or let anyone join.'
            : 'Invite anyone at this camp in the list of players, or friends elsewhere under Friends.'}
        </p>
      )}
      <Rows>
        {leads ? (
          <SwitchRow label='Anyone can join' value={party.isPublic} onChange={(on) => run(setPublic(on))}>
            Everyone comes along when you go to {inMenu ? 'a' : 'another'} camp, also to private ones.
          </SwitchRow>
        ) : (
          <SwitchRow
            label={`Go along with ${leader?.name}`}
            value={party.comesAlong}
            onChange={(on) => run(setComesAlong(on))}
          />
        )}
      </Rows>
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
          {leads && !inMenu && others.some(({ isOnline, player }) => isOnline && !player) && (
            <Button type='button' size='sm' className='font-bold' onClick={() => run(callParty())}>
              Bring everyone
            </Button>
          )}
          {others.some(({ isOnline }) => isOnline) && (
            <Button
              type='button'
              variant='outline'
              size='sm'
              className='font-bold'
              onClick={() => {
                onWrite();
                writeTo('party');
              }}
            >
              Message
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

/** Someone who wants the player in their party. */
export function InviteRow({ invite, run }: { invite: PartyInvite; run: Run }) {
  return (
    <Row one={invite}>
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
  );
}

/** Those who stay together wherever they go, or the parties there are to join. */
export function PartyPage({
  onJoin,
  onWrite,
  onIntroduce,
}: {
  onJoin: (target: Target | null) => void;
  /** Goes to the chat, to write to the party. */
  onWrite: () => void;
  /** Goes to where they can say who they are. */
  onIntroduce: () => void;
}) {
  const party = useStore((state) => state.party);
  const invites = useStore((state) => state.partyInvites);
  const error = useStore((state) => state.error);
  const hasName = useStore((state) => cleanText(state.name, MAX_NAME_LENGTH) !== '');
  const [failed, setFailed] = useState(false);
  const wrong = useWrong();

  const run: Run = (action) => {
    setFailed(false);
    void action.then((worked) => setFailed(!worked));
  };
  if (!hasName)
    return (
      <div className='grid grid-cols-1 gap-4'>
        <p>
          Stay together at any camp, and talk to each other wherever you are. Pick a name first, for the others to know
          you.
        </p>
        <Button type='button' size='lg' className='font-bold' onClick={onIntroduce}>
          Pick a name
        </Button>
      </div>
    );
  return (
    <Scrolling>
      <div className='grid min-w-0 grid-cols-1 content-start gap-6'>
        <Problem>{failed ? (wrong ?? "That didn't work. Try again in a moment.") : error}</Problem>
        <Section title='Invite you to their party'>
          {invites.map((invite) => (
            <InviteRow key={invite.id} invite={invite} run={run} />
          ))}
        </Section>
        {party ? (
          <OwnParty party={party} run={run} onJoin={onJoin} onWrite={onWrite} />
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
