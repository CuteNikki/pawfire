-- Whether they agree to the last minute of what they say in the voice chat being remembered, and when they said so. Null
-- until they've been asked. Only those who agree can talk.
ALTER TABLE accounts ADD COLUMN agrees_to_recording boolean, ADD COLUMN asked_about_recording_at timestamptz;
