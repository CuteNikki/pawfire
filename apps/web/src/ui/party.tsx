import { Crown } from 'lucide-react';
import { useState } from 'react';

import type { PartyMember } from '@campfire/shared';
import type { Target } from '@/camps';
import { Button } from '@/components/ui/button';
import {
  callParty,
  declineParty,
  isLeader,
  joinParty,
  leaveParty,
  partyOthers,
  promote,
  removeFromParty,
  setComesAlong,
} from '@/party';
import { useStore } from '@/store';

import { useBusy } from './camps';
import { Toggle } from './options';
import { MoreButton, Row, Section, type Run } from './people';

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

/** Those who stay together wherever they go, and invitations to other parties. */
export function PartySections({ run, onJoin }: { run: Run; onJoin: (target: Target | null) => void }) {
  const party = useStore((state) => state.party);
  const invites = useStore((state) => state.partyInvites);
  const leads = useStore(isLeader);
  const others = partyOthers({ party });
  const leader = party?.members.find(({ id }) => id === party.leader);

  return (
    <>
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
      {party && (
        <div className='grid grid-cols-1 gap-4'>
          <Section title='Your party'>
            {party.members.map((member) => (
              <MemberRow key={member.id} member={member} run={run} onJoin={onJoin} />
            ))}
          </Section>
          {party.waiting.length > 0 && (
            <p className='text-sm wrap-anywhere text-muted-foreground'>
              Waiting for {party.waiting.map(({ name }) => name).join(', ')}
            </p>
          )}
          {!leads && (
            <Toggle
              label={`Go along with ${leader?.name}`}
              value={party.comesAlong}
              onChange={(on) => run(setComesAlong(on))}
            />
          )}
          <div className='grid auto-cols-fr grid-flow-col gap-2'>
            {leads && others.some(({ isOnline, player }) => isOnline && !player) && (
              <Button type='button' size='sm' className='font-bold' onClick={() => run(callParty())}>
                Bring everyone
              </Button>
            )}
            <Button type='button' variant='outline' size='sm' className='font-bold' onClick={() => run(leaveParty())}>
              Leave party
            </Button>
          </div>
        </div>
      )}
    </>
  );
}
