-- Add phone and email fields to venues table
ALTER TABLE venues ADD COLUMN IF NOT EXISTS phone VARCHAR(50);
ALTER TABLE venues ADD COLUMN IF NOT EXISTS email VARCHAR(255);

