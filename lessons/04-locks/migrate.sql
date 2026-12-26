SET application_name = 'lab-migration';
SET lock_timeout = '15s';
ALTER TABLE dbre_lock_demo ADD COLUMN IF NOT EXISTS migrated_at timestamptz;
