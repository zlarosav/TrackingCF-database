-- Migration 008: Per-category public profile visibility settings

ALTER TABLE account_profiles
    ADD COLUMN IF NOT EXISTS show_personal BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS show_academic BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS show_handles BOOLEAN NOT NULL DEFAULT TRUE;
