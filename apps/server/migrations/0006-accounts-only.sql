-- Whether a camp is only for players with an account, as others can't be blocked
ALTER TABLE camps ADD COLUMN accounts_only boolean NOT NULL DEFAULT false;
