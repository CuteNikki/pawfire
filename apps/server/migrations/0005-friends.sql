CREATE TABLE friends (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  asked_by uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  asked uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  -- 'asked', 'friends', 'declined', which only looks like 'asked' to whoever did, or 'dropped' once they took that back
  state text NOT NULL DEFAULT 'asked',
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (asked_by <> asked)
);
-- Only once for two people, whoever asked
CREATE UNIQUE INDEX friends_pair ON friends (least(asked_by, asked), greatest(asked_by, asked));
CREATE INDEX friends_asked_by ON friends (asked_by);
CREATE INDEX friends_asked ON friends (asked);

CREATE TABLE blocks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  account uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  blocked uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (account, blocked),
  CHECK (account <> blocked)
);
CREATE INDEX blocks_blocked ON blocks (blocked);
