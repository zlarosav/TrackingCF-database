-- Migration 009: Public social links (unverified) and visibility flag on account_profiles

ALTER TABLE account_profiles
    ADD COLUMN IF NOT EXISTS social_links JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS show_socials BOOLEAN NOT NULL DEFAULT TRUE;
