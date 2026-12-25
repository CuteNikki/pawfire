import type { Party, PartyInviteResult, PartyJoinResult, PartyNews } from '@campfire/shared';

import { FAILED, relationTo, send } from './friends';
import { addLine, useStore } from './store';

const ADDRESS = '/api/party';

/** Something of the player's or of others that goes by an id. */
interface Known {
  id: string;
  name: string;
}

/** The others in the player's party. */
export const partyOthers = ({ party }: { party: Party | null } = useStore.getState()) =>
  party?.members.filter(({ id }) => id !== party.you) ?? [];
export const isLeader = ({ party }: { party: Party | null } = useStore.getState()) =>
  party !== null && party.leader === party.you;

const fail = (text = FAILED) => {
  addLine(null, text, 'error');
  return false;
};

/** Whether someone at the camp is in the player's party, or has been invited to it. */
export const isInParty = (player: string, { party }: { party: Party | null }) =>
  party !== null && [...party.members, ...party.waiting].some((one) => one.player === player);

/** Invites someone at the camp, or a friend by the id of the friendship, and tells in the chat how it went, as do all of these. */
export async function inviteToParty({ id, name }: Known) {
  if (relationTo(id) === 'blocked') return fail(`You blocked ${name}. Unblock them first`);
  const answer = await send('POST', `${ADDRESS}/invites`, { who: id });
  const result = answer?.['result'] as PartyInviteResult | undefined;
  if (result === 'invited') {
    addLine(null, `You invited ${name} to your party`);
    return true;
  }
  if (!result) return fail();
  const problems = {
    already: `${name} is in your party already, or hasn't answered yet`,
    full: 'There is no room for more in your party',
    gone: `${name} isn't there right now`,
    guest: `${name} plays without an account, and needs one for parties`,
    closed: `${name} doesn't take invites to parties`,
  };
  return fail(problems[result]);
}

export async function joinParty({ id, name }: Known) {
  const answer = await send('PUT', `${ADDRESS}/invites/${id}`);
  const result = answer?.['result'] as PartyJoinResult | undefined;
  if (result === 'joined') {
    addLine(null, `You joined the party of ${name}`);
    return true;
  }
  if (!result) return fail();
  return fail(result === 'full' ? 'There is no room in that party anymore' : "You can't join that party anymore");
}

const change = async (method: string, path = '', body?: unknown) =>
  (await send(method, `${ADDRESS}${path}`, body)) !== null || fail();

export const declineParty = ({ id }: Known) => change('DELETE', `/invites/${id}`);
export const leaveParty = async () => {
  const worked = await change('DELETE');
  if (worked) addLine(null, 'You left the party');
  return worked;
};
/** Only the leader can do these three. */
export const removeFromParty = ({ id }: Known) => change('DELETE', `/members/${id}`);
export const promote = ({ id }: Known) => change('POST', `/members/${id}/promote`);
export const callParty = async () => {
  const worked = await change('POST', '/call');
  if (worked) addLine(null, 'You called your party to this camp');
  return worked;
};
/** Whether the player goes where the leader goes. */
export const setComesAlong = (comesAlong: boolean) => change('PUT', '', { comesAlong });

/** Tells in the chat what happened. */
export function hearFromParty({ kind, name, camp }: PartyNews) {
  const lines = {
    invited: `${name} invites you to their party. Answer under Menu > Friends`,
    joined: `${name} joined the party`,
    left: `${name} left the party`,
    declined: `${name} doesn't want to join the party right now`,
    removed: "You aren't in the party anymore",
    promoted: isLeader() ? 'You lead the party now' : `${name} leads the party now`,
    called: `${name} wants everyone at ${camp}. Go there under Menu > Friends`,
  };
  addLine(null, lines[kind]);
}
