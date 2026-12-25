import {
  parseCode,
  type CampDetails,
  type CampListing,
  type CampsAnswer,
  type OwnCamp,
  type SkyChange,
} from '@campfire/shared';

import { useStore } from './store';

const SAVED = 'campfire:camp';
/** In the address of an invitation. */
const PARAMETER = 'camp';
export const NO_SUCH_CAMP = "There's no camp with that code. Codes have six letters and numbers.";

/** The camp that whoever plays next goes to. */
export interface Target {
  code: string;
  /** Null until the server has said so. */
  name: string | null;
}

/** Picks the camp to join next, or everyone's with null. It's still that one the next time. */
export function setTarget(target: Target | null) {
  const { code, name } = useStore.getState().target ?? {};
  if (code === target?.code && name === target?.name) return;
  useStore.setState({ target });
  try {
    if (target) localStorage.setItem(SAVED, JSON.stringify(target));
    else localStorage.removeItem(SAVED);
  } catch {
    // Then it's only for this visit
  }
}

function readTarget(): Target | null {
  try {
    const saved: unknown = JSON.parse(localStorage.getItem(SAVED) ?? 'null');
    if (typeof saved !== 'object' || saved === null) return null;
    const { code, name } = saved as Record<string, unknown>;
    const parsed = parseCode(code);
    return parsed ? { code: parsed, name: typeof name === 'string' ? name : null } : null;
  } catch {
    return null;
  }
}

/** Goes to the camp of the invitation that led here, or back to the last one. */
export function startCamps() {
  const saved = readTarget();
  const { searchParams, pathname, hash } = new URL(location.href);
  const invited = searchParams.get(PARAMETER);
  if (invited !== null) {
    searchParams.delete(PARAMETER);
    history.replaceState(null, '', `${pathname}${searchParams.size ? `?${searchParams}` : ''}${hash}`);
  }
  const code = invited === null ? null : parseCode(invited);
  if (invited !== null && !code) useStore.setState({ error: NO_SUCH_CAMP });
  setTarget(code && code !== saved?.code ? { code, name: null } : saved);
  const { target } = useStore.getState();
  if (target) void check(target, code !== null);
}

/** Finds out what the camp is called by now, and whether it's still there. */
async function check({ code }: Target, wasInvited: boolean) {
  const camp = await findCamp(code);
  if (camp === 'unreachable' || useStore.getState().target?.code !== code) return;
  setTarget(camp && { code, name: camp.name });
  if (!camp && wasInvited) useStore.setState({ error: NO_SUCH_CAMP });
}

/** What to send to others for them to join. */
export const inviteTo = (code: string) => `${location.origin}/?${PARAMETER}=${code}`;

/** The camp with this code, or null if there's none. */
export async function findCamp(code: string): Promise<CampListing | null | 'unreachable'> {
  try {
    const response = await fetch(`/api/camps/${code}`);
    if (response.status === 404) return null;
    return response.ok ? ((await response.json()) as CampListing) : 'unreachable';
  } catch {
    return 'unreachable';
  }
}

export async function listCamps(): Promise<CampsAnswer | 'unreachable'> {
  try {
    const response = await fetch('/api/camps');
    return response.ok ? ((await response.json()) as CampsAnswer) : 'unreachable';
  } catch {
    return 'unreachable';
  }
}

const OWN = '/api/camps/mine';

/** The player's own camp, or null if they have none. */
export async function readOwnCamp(): Promise<OwnCamp | null | 'unreachable'> {
  try {
    const response = await fetch(OWN);
    if (response.status === 404) return null;
    return response.ok ? ((await response.json()) as OwnCamp) : 'unreachable';
  } catch {
    return 'unreachable';
  }
}

/** Changes it, for those who are there as well. Whether it worked. */
export async function changeOwnCamp(details: CampDetails | undefined, changes: SkyChange[]) {
  try {
    return (await fetch(OWN, { method: 'PUT', body: JSON.stringify({ details, changes }) })).ok;
  } catch {
    return false;
  }
}

/** Makes the player's own camp, with what they changed about its sky. Null when it didn't work. */
export async function makeCamp(details: CampDetails, changes: SkyChange[]): Promise<CampListing | null> {
  try {
    const response = await fetch('/api/camps', { method: 'POST', body: JSON.stringify({ details, changes }) });
    return response.ok ? ((await response.json()) as CampListing) : null;
  } catch {
    return null;
  }
}
