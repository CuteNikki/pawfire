import { expect, test } from 'bun:test';

import { DEFAULT_PRIVACY, parsePrivacy, parsePrivacyChanges } from './privacy';

test('what was never changed is as it is for everyone', () => {
  expect(parsePrivacy({})).toEqual(DEFAULT_PRIVACY);
  expect(parsePrivacy(null)).toEqual(DEFAULT_PRIVACY);
  expect(parsePrivacy({ seen: 'nothing' })).toEqual({ ...DEFAULT_PRIVACY, seen: 'nothing' });
});

test('only what makes sense is changed', () => {
  expect(parsePrivacyChanges({ seen: 'online', whispers: 'friends', campInvites: false })).toEqual({
    seen: 'online',
    whispers: 'friends',
    campInvites: false,
  });
  expect(
    parsePrivacyChanges({ seen: 'everything', whispers: true, partyInvites: false, friendRequests: 'no', other: 1 }),
  ).toEqual({});
  expect(parsePrivacyChanges('nothing')).toEqual({});
});
