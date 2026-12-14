-- Migration 010: Admin role on registered accounts (zlarosav always admin by default)

ALTER TABLE accounts
    ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE accounts
SET is_admin = TRUE
WHERE LOWER(username) = 'zlarosav';

CREATE INDEX IF NOT EXISTS idx_accounts_is_admin
    ON accounts (is_admin)
    WHERE is_admin = TRUE;

-- Re-point tracking_approved_by to accounts(id) so account admins can approve tracking cleanly
UPDATE accounts
SET tracking_approved_by = NULL
WHERE tracking_approved_by IS NOT NULL
  AND tracking_approved_by NOT IN (SELECT id FROM accounts);

ALTER TABLE accounts
    DROP CONSTRAINT IF EXISTS accounts_tracking_approved_by_fkey;

ALTER TABLE accounts
    ADD CONSTRAINT accounts_tracking_approved_by_fkey
    FOREIGN KEY (tracking_approved_by) REFERENCES accounts(id) ON DELETE SET NULL;
