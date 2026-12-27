import { expect, test } from 'bun:test';

import type { CampEdit, StaffEvent } from '@campfire/shared';

import { describeCampEvent, describeEdit, describeStaffEvent } from './history-words';

test('changes are told in the words of the menu', () => {
  const told = (edit: CampEdit) => {
    const { what, before, after } = describeEdit(edit);
    return `${what}: ${before} > ${after}`;
  };
  expect(told({ what: 'name', before: 'Cozy corner', after: 'Rainy corner' })).toBe('Name: Cozy corner > Rainy corner');
  expect(told({ what: 'isPublic', before: true, after: false })).toBe('Who can come: Everyone > With an invite');
  expect(told({ what: 'voice', before: false, after: true })).toBe('Voice chat: Off > On');
  expect(told({ what: 'tags', before: [], after: ['chill', 'fishing'] })).toBe('Tags: None > Chill, Fishing');
  expect(told({ what: 'zone', before: null, after: 'America/New_York' })).toBe("Time zone: The camp's own > New York");
  expect(told({ what: 'seasonDays', before: null, after: 3 })).toBe('Days a season has: Calendar > 3');
  // From a newer server
  expect(told({ what: 'moon' as 'name', before: 'new', after: 'full' })).toBe('Moon: new > full');
});

test('nobody is ever called only a moderator', () => {
  const whom = { name: 'Ben', look: null, isGuest: false };
  expect(describeCampEvent({ action: 'pick-camp-moderator', whom })).toBe('Made Ben a camp moderator');
  const event: StaffEvent = {
    id: '1',
    at: 0,
    action: 'pick-game-moderator',
    by: 'Robin',
    measure: null,
    until: null,
    whom,
    reason: null,
    note: '',
    camp: null,
    edits: [],
  };
  expect(describeStaffEvent(event)).toEqual(['Made Ben a game moderator', '']);
  expect(describeStaffEvent({ ...event, action: 'measure', measure: 'warn', reason: 'spam', note: 'Again' })).toEqual([
    'Warning for Ben',
    'Spam, Again',
  ]);
  expect(describeCampEvent({ action: 'something' as 'edit', whom })).toBe('Did something');
});
