-- What time, weather and season it is at a camp, and how they go on, for after a restart
CREATE TABLE camps (
  name text PRIMARY KEY,
  state jsonb NOT NULL,
  saved_at timestamptz NOT NULL DEFAULT now()
);
