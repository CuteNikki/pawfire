import {
  MOST_CAMP_MODERATORS,
  type CampHistoryAnswer,
  type CampModerator,
  type KeptOut,
  type PickResult,
  type SendOutResult,
} from '@campfire/shared';

import { FAILED, send } from './friends';
import { addAbout, campRank, useStore, whoIs } from './store';

/** The player's own camp, wherever they are, or the code of the one they help with. */
export type CampAddress = string;
export const OWN_CAMP: CampAddress = 'mine';
/** The camp they are at, which they look after. */
export const campHere = (): CampAddress =>
  campRank() === 'owner' ? OWN_CAMP : (useStore.getState().camp?.about.code ?? OWN_CAMP);
const nameHere = () => useStore.getState().camp?.about.name ?? 'your camp';

const at = (camp: CampAddress, what: string) => `/api/camps/${camp}/${what}`;

/** Sends someone out of the camp they are at, and maybe keeps them out. */
export async function sendOut(player: string, name: string, stays: boolean) {
  const who = whoIs(player, name);
  const camp = nameHere();
  const answer = await send('POST', at(campHere(), 'kept-out'), { player, stays });
  const result = answer?.['result'] as SendOutResult | undefined;
  if (result === 'done') {
    addAbout(who, stays ? `{name} can't come to ${camp} anymore` : 'You sent {name} out');
    return;
  }
  const problems = {
    gone: "{name} isn't here anymore",
    staff: '{name} looks after the game, and can stay',
    team: '{name} looks after this camp too',
  };
  addAbout(who, result ? problems[result] : FAILED, 'error');
}

/** Everyone who can't come to a camp. Null if that didn't work. */
export const readKeptOut = async (camp: CampAddress) =>
  ((await send('GET', at(camp, 'kept-out')))?.['keptOut'] as KeptOut[] | undefined) ?? null;
export const letIn = async (camp: CampAddress, id: string) =>
  (await send('DELETE', at(camp, `kept-out/${id}`))) !== null;

/** Has someone who is there help with the player's camp, and with no other. */
export async function pickCampModerator(player: string, name: string) {
  const who = whoIs(player, name);
  const camp = nameHere();
  const answer = await send('POST', at(OWN_CAMP, 'camp-moderators'), { player });
  const result = answer?.['result'] as PickResult | undefined;
  if (result === 'done') {
    addAbout(who, `{name} is a camp moderator of ${camp} now`);
    return;
  }
  const problems = {
    gone: "{name} isn't here anymore",
    guest: '{name} needs an account for that',
    full: `A camp can have ${MOST_CAMP_MODERATORS} camp moderators at most`,
  };
  addAbout(who, result ? problems[result] : FAILED, 'error');
}

/** Does without someone, by their id on the list, or their id at the camp. */
export const dropCampModerator = async (id: string) =>
  (await send('DELETE', at(OWN_CAMP, `camp-moderators/${id}`))) !== null;
/** The same for someone who is there, and says so. */
export async function dropCampModeratorHere(player: string, name: string) {
  const who = whoIs(player, name);
  const camp = nameHere();
  if (await dropCampModerator(player)) addAbout(who, `{name} isn't a camp moderator of ${camp} anymore`);
  else addAbout(who, FAILED, 'error');
}
/** The player doesn't help with a camp anymore. */
export const stopHelping = async (camp: CampAddress) => (await send('DELETE', at(camp, 'camp-moderators/me'))) !== null;

export const readCampModerators = async (camp: CampAddress) =>
  ((await send('GET', at(camp, 'camp-moderators')))?.['campModerators'] as CampModerator[] | undefined) ?? null;

/** What happened at a camp, from the last on or before another one. Null if that didn't work. */
export const readCampHistory = async (camp: CampAddress, before: string | null) =>
  (await send('GET', at(camp, `history${before ? `?before=${before}` : ''}`))) as unknown as CampHistoryAnswer | null;
