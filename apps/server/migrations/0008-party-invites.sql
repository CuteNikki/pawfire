-- Party invites no longer only come from friends, so it's whose: 'everyone', 'friends' or 'nobody' instead of on and off
UPDATE accounts SET privacy = CASE privacy->'partyInvites'
  WHEN 'false' THEN jsonb_set(privacy, '{partyInvites}', '"nobody"')
  ELSE privacy - 'partyInvites'
END
WHERE jsonb_typeof(privacy->'partyInvites') = 'boolean';
