-- For people to see which account they are signed in to, as it was when they last signed in. Not there before they did again.
ALTER TABLE accounts
  ADD COLUMN discord_name text,
  -- Discord's name for the picture, or nothing for those without one
  ADD COLUMN discord_avatar text;
