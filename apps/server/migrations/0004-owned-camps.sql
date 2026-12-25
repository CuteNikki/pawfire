-- Camps belong to someone from now on. Whatever was changed at the only one so far would stay like that for good, as it
-- belongs to nobody.
DROP TABLE camps;
CREATE TABLE camps (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  -- What others join it with, or 'everyone' for the one that belongs to nobody
  code text NOT NULL UNIQUE,
  -- One for each account
  owner_id uuid UNIQUE REFERENCES accounts (id) ON DELETE CASCADE,
  name text NOT NULL,
  is_public boolean NOT NULL,
  size integer NOT NULL,
  tags jsonb NOT NULL,
  -- What time, weather and season it is there, and how they go on
  sky jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  saved_at timestamptz NOT NULL DEFAULT now()
);
