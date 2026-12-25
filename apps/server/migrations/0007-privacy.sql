-- What others can see of someone and ask of them. Only what they have changed
ALTER TABLE accounts ADD COLUMN privacy jsonb NOT NULL DEFAULT '{}';
