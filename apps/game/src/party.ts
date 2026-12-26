import {
  BROWSER_HEADER,
  type Look,
  type Party,
  type PartyInviteResult,
  type PartyJoinResult,
  type PartyNews,
  type PublicParty,
} from '@campfire/shared';

import { FAILED, relationTo, send as sendAs } from './friends';
import { readBrowser } from './storage';
import { addAbout, addLine, useStore, whoIs, type Sender } from './store';

/** Whether the player is in the menu that the game opens with, where they can have a party already. */
export const isInMenu = ({ phase } = useStore.getState()) => phase === 'menu' || phase === 'joining';

const ADDRESS = '/api/party';
const PARTIES = '/api/parties';

/** Guests can be in parties too, so it says who they are. */
const send = (method: string, address: string, body?: unknown) =>
  sendAs(method, address, body, { [BROWSER_HEADER]: readBrowser() });

/** Whether this server has parties. Tells the player if not. */
export function hasParties() {
  if (useStore.getState().account !== null) return true;
  addLine(null, 'There are no parties on this server', 'error');
  return false;
}

/** Something of the player's or of others that goes by an id. */
interface Known {
  id: string;
  name: string;
  look?: Look | null;
}

/** The others in the player's party. */
export const partyOthers = ({ party }: { party: Party | null } = useStore.getState()) =>
  party?.members.filter(({ id }) => id !== party.you) ?? [];
export const isLeader = ({ party }: { party: Party | null } = useStore.getState()) =>
  party !== null && party.leader === party.you;

const fail = (text = FAILED, who?: Sender) => {
  if (who) addAbout(who, text, 'error');
  else addLine(null, text, 'error');
  return false;
};

/** What asking someone at the camp to join the party is called, and whether that's still to be done. */
export function partyAsk(player: string, { party }: { party: Party | null }) {
  const isThem = (one: { player: string | null }) => one.player === player;
  if (party?.members.some(isThem)) return 'In your party';
  return party?.waiting.some(isThem) ? 'Invited' : null;
}

/** Invites someone at the camp, or a friend by the id of the friendship, and tells in the chat how it went, as do all of these. */
export async function inviteToParty({ id, name, look }: Known) {
  const who = whoIs(id, name, look);
  if (relationTo(id) === 'blocked') return fail('You blocked {name}. Unblock them first', who);
  const answer = await send('POST', `${ADDRESS}/invites`, { who: id });
  const result = answer?.['result'] as PartyInviteResult | undefined;
  if (result === 'invited') {
    addAbout(who, 'You invited {name} to your party');
    return true;
  }
  if (!result) return fail();
  const problems = {
    already: "{name} is in your party already, or hasn't answered yet",
    full: 'There is no room for more in your party',
    gone: "{name} isn't there right now",
    closed: "{name} doesn't take invites to parties",
  };
  return fail(problems[result], who);
}

async function join(who: Sender, answering: Promise<Record<string, unknown> | null>) {
  const answer = await answering;
  const result = answer?.['result'] as PartyJoinResult | undefined;
  if (result === 'joined') {
    addAbout(who, 'You joined the party of {name}');
    return true;
  }
  if (!result) return fail();
  return fail(
    result === 'full' ? 'There is no room in that party anymore' : "{name} isn't in a party you can join",
    who,
  );
}
/** A public one, or one that the player is invited to. */
export const joinParty = ({ id, name, look }: Known) => join(whoIs(id, name, look), send('PUT', `${PARTIES}/${id}`));
/** The one that someone at the camp or a friend is in. An invitation goes by its party instead. */
export async function joinPartyOf({ id, name }: Known) {
  if (useStore.getState().partyInvites.some((invite) => invite.id === id)) return joinParty({ id, name });
  return join(whoIs(id, name), send('POST', PARTIES, { who: id }));
}

/** Those that anyone can join, or null if they can't be read. */
export async function readPublicParties() {
  const answer = await send('GET', PARTIES);
  return answer && (answer['parties'] as PublicParty[]);
}

const change = async (method: string, path = '', body?: unknown) =>
  (await send(method, `${ADDRESS}${path}`, body)) !== null || fail();

export async function createParty() {
  if (useStore.getState().party) return fail('You are in a party already');
  const worked = await change('POST');
  if (worked) addLine(null, 'You started a party. /party invite @name asks someone to join');
  return worked;
}
export const declineParty = ({ id }: Known) => change('DELETE', `/invites/${id}`);
export const leaveParty = async () => {
  const worked = await change('DELETE');
  if (worked) addLine(null, 'You left the party');
  return worked;
};
/** Only the leader can do these. */
export const setPublic = (isPublic: boolean) => change('PUT', '', { isPublic });
export const endParty = () => change('POST', '/end');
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
export function hearFromParty({ kind, name, look, camp }: PartyNews) {
  const lines = {
    invited: '{name} invites you to their party. Answer in the list of players',
    joined: '{name} joined the party',
    left: '{name} left the party',
    declined: "{name} doesn't want to join the party right now",
    removed: "You aren't in the party anymore",
    promoted: isLeader() ? 'You lead the party now' : '{name} leads the party now',
    called: `{name} wants everyone at ${camp}. Go there under Menu > Party`,
    public: 'Anyone can join the party now',
    private: 'The party is only for those with an invite now',
    ended: '{name} ended the party',
  };
  addAbout(whoIs(null, name, look), lines[kind]);
}
