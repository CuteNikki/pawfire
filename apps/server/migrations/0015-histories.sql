-- Whom owners have picked to help with their camp
CREATE TABLE camp_moderators (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  camp uuid NOT NULL REFERENCES camps (id) ON DELETE CASCADE,
  account uuid NOT NULL REFERENCES accounts (id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (camp, account)
);
CREATE INDEX camp_moderators_account ON camp_moderators (account);

-- What was done and changed at a camp, for its owner and those who help. The ids are in the order of time.
CREATE TABLE camp_history (
  id uuid PRIMARY KEY,
  camp uuid NOT NULL REFERENCES camps (id) ON DELETE CASCADE,
  action text NOT NULL,
  -- Who did it, and whom it's about. Their names come from their accounts, so they go when those are deleted.
  by_account uuid REFERENCES accounts (id) ON DELETE SET NULL,
  account uuid REFERENCES accounts (id) ON DELETE SET NULL,
  -- For guests, who have nothing else
  guest_name text,
  guest_look jsonb,
  -- Each with what it was before and after
  edits jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX camp_history_camp ON camp_history (camp, id);
CREATE INDEX camp_history_created_at ON camp_history (created_at);
CREATE INDEX camp_history_by_account ON camp_history (by_account);
CREATE INDEX camp_history_account ON camp_history (account);

-- What those who look after the game do, besides what's in measures and reports already
CREATE TABLE staff_actions (
  id uuid PRIMARY KEY,
  action text NOT NULL,
  -- Who did it, by the name they had, like in the others
  by_account uuid REFERENCES accounts (id) ON DELETE SET NULL,
  taken_by text NOT NULL,
  name text,
  look jsonb,
  note text NOT NULL,
  camp text,
  edits jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX staff_actions_created_at ON staff_actions (created_at);
CREATE INDEX staff_actions_by_account ON staff_actions (by_account);
