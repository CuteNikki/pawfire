-- Developers can change what everyone's camp is called, who fits in and so on. Until now only its sky counted, and the rest was what
-- it had been when that was first saved.
UPDATE camps SET name = 'Everyone''s camp', is_public = true, accounts_only = false, voice = true, size = 100, tags = '[]'
WHERE code = 'everyone';
