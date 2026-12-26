-- What someone said around a report about their voice, as a sound file. It goes as soon as a moderator is done with the
-- report, and after two weeks at the latest.
CREATE TABLE report_sounds (
  report uuid PRIMARY KEY REFERENCES reports (id) ON DELETE CASCADE,
  sound bytea NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
