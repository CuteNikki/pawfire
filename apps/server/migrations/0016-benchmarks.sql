-- What the game's benchmark found on a device, from those who have shared it. Nothing in here says who that was. It goes after a while,
-- see benchmark-store.ts.
CREATE TABLE benchmarks (
  id uuid PRIMARY KEY,
  report text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX benchmarks_created_at ON benchmarks (created_at);
