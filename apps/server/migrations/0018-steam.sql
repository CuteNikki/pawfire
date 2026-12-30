-- An account belongs to someone at Discord, at Steam, or both. Never to nobody.
ALTER TABLE accounts
  ALTER COLUMN discord_id DROP NOT NULL,
  ADD COLUMN steam_id text UNIQUE,
  ADD CONSTRAINT accounts_somebodys CHECK (discord_id IS NOT NULL OR steam_id IS NOT NULL);

-- Whom it's about has both as well, so that a ban counts wherever they come from
ALTER TABLE measures ADD COLUMN steam_id text;
ALTER TABLE reports ADD COLUMN steam_id text;
