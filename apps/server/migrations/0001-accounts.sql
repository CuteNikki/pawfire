CREATE TABLE accounts (
  id uuid PRIMARY KEY,
  discord_id text NOT NULL UNIQUE,
  -- Counts up with every change. Nothing is saved yet at 0.
  revision integer NOT NULL DEFAULT 0,
  save jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  saved_at timestamptz
);

CREATE TABLE sessions (
  -- SHA-256 of what's in the cookie, so nobody can sign in with what's in here
  token_hash text PRIMARY KEY,
  account_id uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL
);
CREATE INDEX sessions_account ON sessions (account_id);
CREATE INDEX sessions_expiry ON sessions (expires_at);
