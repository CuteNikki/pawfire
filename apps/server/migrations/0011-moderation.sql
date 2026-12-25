-- Who helps to look after the whole game. Developers are listed in the server's settings instead.
ALTER TABLE accounts ADD COLUMN is_moderator boolean NOT NULL DEFAULT false;

-- What was done about someone: warnings and kicks, and bans for as long as they last
CREATE TABLE measures (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  measure text NOT NULL,
  -- Whom it's about: by the ID at Discord, as a ban would end with a deleted account, or for guests by what their
  -- browser calls itself
  discord_id text,
  browser text,
  name text NOT NULL,
  look jsonb,
  reason text NOT NULL,
  note text NOT NULL,
  -- Who did it, and who ended it early, by the names they had
  taken_by text NOT NULL,
  lifted_by text,
  created_at timestamptz NOT NULL DEFAULT now(),
  -- Null if it's for good, or if there's nothing to end
  until timestamptz,
  lifted_at timestamptz
);
CREATE INDEX measures_created_at ON measures (created_at);

CREATE TABLE reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  discord_id text,
  browser text,
  name text NOT NULL,
  look jsonb,
  reason text NOT NULL,
  note text NOT NULL,
  reported_by text NOT NULL,
  camp text NOT NULL,
  -- What they had written that whoever reported them could read
  lines jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  handled_by text,
  handled_at timestamptz
);
CREATE INDEX reports_open ON reports (created_at) WHERE handled_at IS NULL;

-- Whom owners don't want at their camp. They aren't blocked, so everything else goes on.
CREATE TABLE kept_out (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  account uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (owner, account),
  CHECK (owner <> account)
);
CREATE INDEX kept_out_account ON kept_out (account);
