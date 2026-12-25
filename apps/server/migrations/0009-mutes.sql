-- Whose voice someone doesn't want to hear
CREATE TABLE mutes (
  account uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  muted uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (account, muted),
  CHECK (account <> muted)
);
CREATE INDEX mutes_muted ON mutes (muted);
