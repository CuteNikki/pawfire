-- What a camp's island is made out of. Those that were there before get one of their own as well.
ALTER TABLE camps ADD COLUMN seed bigint NOT NULL DEFAULT floor(random() * 4294967296)::bigint
  CHECK (seed >= 0 AND seed < 4294967296);
