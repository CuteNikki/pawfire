import { expect, test } from 'bun:test';

import type { Friend, PartyMember } from '@campfire/shared';

import { parseVolumes, volumeOf, withVolume } from './volumes';

const friend = (id: string, player: string | null, member: string | null) => ({ id, player, member }) as Friend;
const inParty = (id: string, player: string | null) => ({ id, player }) as PartyMember;
const nobody = { friends: null, party: null };

test('someone without a volume of their own is as loud as usual', () => {
  expect(volumeOf('mia', { ...nobody, volumes: { ben: 30 } })).toBe(100);
  expect(volumeOf('ben', { ...nobody, volumes: { ben: 0 } })).toBe(0);
});

test('someone is as loud at the camp as in the party', () => {
  const party = { members: [inParty('mia in the party', 'mia')] };
  const volumes = withVolume('mia', 40, { friends: null, party, volumes: {} });
  expect(volumeOf('mia in the party', { friends: null, party, volumes })).toBe(40);
});

test('a friend is as loud the next time, whatever they go by then', () => {
  const now = { friends: { friends: [friend('mia', 'here', null)] }, party: null };
  const volumes = withVolume('here', 60, { ...now, volumes: {} });
  const later = {
    friends: { friends: [friend('mia', null, 'member')] },
    party: { members: [inParty('member', null)] },
  };
  expect(volumeOf('member', { ...later, volumes })).toBe(60);
  // And it changes for all of them
  expect(volumeOf('here', { ...now, volumes: withVolume('member', 100, { ...later, volumes }) })).toBe(100);
});

test('only volumes there can be are read again', () => {
  expect(parseVolumes({ mia: 60, ben: 900, tom: '50', kim: -10 })).toEqual({ mia: 60 });
  expect(parseVolumes('loud')).toEqual({});
});
