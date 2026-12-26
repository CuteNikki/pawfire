import type { FriendsAnswer, Party } from '@campfire/shared';

/** How loud voices are, in percent of how they come in. Some microphones are quiet. */
export const PLAYER_VOLUME = { least: 0, usual: 100, most: 200, step: 10 };

export type Volumes = Readonly<Record<string, number>>;

/** Those of friends, who go by the same id the next time. */
const SAVED = 'campfire:volumes';

const isVolume = (value: unknown): value is number =>
  typeof value === 'number' && value >= PLAYER_VOLUME.least && value <= PLAYER_VOLUME.most;

/** Makes volumes of whatever was saved. */
export function parseVolumes(saved: unknown): Volumes {
  if (typeof saved !== 'object' || saved === null) return {};
  return Object.fromEntries(Object.entries(saved).filter(([, volume]) => isVolume(volume)));
}

export function readVolumes(): Volumes {
  try {
    return parseVolumes(JSON.parse(localStorage.getItem(SAVED) ?? 'null'));
  } catch {
    return {};
  }
}

/** Only friends can be told apart from everyone else the next time. */
export function writeVolumes(volumes: Volumes, friends: FriendsAnswer | null) {
  // Without an answer from the server, those that were there before are still friends
  const kept = [...(friends?.friends.map(({ id }) => id) ?? []), ...Object.keys(readVolumes())];
  try {
    localStorage.setItem(
      SAVED,
      JSON.stringify(Object.fromEntries(Object.entries(volumes).filter(([id]) => kept.includes(id)))),
    );
  } catch {
    // Then it's only for this visit
  }
}

interface Known {
  friends: Pick<FriendsAnswer, 'friends'> | null;
  party: Pick<Party, 'members'> | null;
}

/** What someone goes by for longer than they are here, by one of the other ids they have. */
const friendIdOf = (id: string, { friends }: Known) =>
  friends?.friends.find(({ player, member }) => player === id || member === id)?.id;

/** Everything someone goes by: as a friend, at the camp and in the party. */
function idsOf(id: string, known: Known) {
  const member = known.party?.members.find((one) => one.id === id || one.player === id);
  const ids = [friendIdOf(id, known), member?.player, member?.id, id];
  return [...new Set(ids.filter((one) => typeof one === 'string'))];
}

/** How loud someone is for the player, in percent. */
export function volumeOf(id: string, { volumes, ...known }: Known & { volumes: Volumes }) {
  return (
    idsOf(id, known)
      .map((one) => volumes[one])
      .find(isVolume) ?? PLAYER_VOLUME.usual
  );
}

/** The volumes with someone's changed. Friends keep theirs, and others until one of them leaves. */
export function withVolume(id: string, volume: number, { volumes, ...known }: Known & { volumes: Volumes }): Volumes {
  const ids = idsOf(id, known);
  const others = Object.entries(volumes).filter(([one]) => !ids.includes(one));
  if (volume === PLAYER_VOLUME.usual) return Object.fromEntries(others);
  const friend = friendIdOf(id, known);
  return Object.fromEntries([...others, ...(friend ? [friend] : ids).map((one) => [one, volume] as const)]);
}
