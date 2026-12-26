-- Whether those at a camp can talk to each other. Everyone could before.
ALTER TABLE camps ADD COLUMN voice boolean NOT NULL DEFAULT true;
