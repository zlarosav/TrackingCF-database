-- Migration 007: Support profile-token verification challenges (AtCoder Affiliation & LeetCode Summary)

ALTER TABLE verification_challenges
    ALTER COLUMN problem_id DROP NOT NULL;

ALTER TABLE verification_challenges
    ADD COLUMN IF NOT EXISTS verification_token VARCHAR(32);

UPDATE verification_challenges
SET status = 'cancelled'
WHERE platform IN ('VJUDGE', 'ATCODER', 'LEETCODE')
  AND status = 'pending';
