-- How big a camp's island is. Those that were there before are as big as they were.
ALTER TABLE camps ADD COLUMN island text NOT NULL DEFAULT 'medium' CHECK (island IN ('small', 'medium', 'large', 'huge'));
UPDATE camps SET island = 'huge' WHERE owner_id IS NULL;
