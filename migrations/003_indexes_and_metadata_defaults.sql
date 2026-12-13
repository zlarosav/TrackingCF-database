-- Migration 003: Performance indexes and default system metadata

CREATE INDEX IF NOT EXISTS idx_users_handle ON users (handle);
CREATE INDEX IF NOT EXISTS idx_users_enabled ON users (enabled);

CREATE INDEX IF NOT EXISTS idx_submissions_user_time ON submissions (user_id, submission_time DESC);
CREATE INDEX IF NOT EXISTS idx_submissions_platform_contest ON submissions (platform, contest_id);
CREATE INDEX IF NOT EXISTS idx_submissions_user_rating ON submissions (user_id, rating);
CREATE INDEX IF NOT EXISTS idx_submissions_submission_time ON submissions (submission_time DESC);

CREATE INDEX IF NOT EXISTS idx_notifications_created_at ON notifications (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_chat_messages_session ON chat_messages (session_id);
CREATE INDEX IF NOT EXISTS idx_chat_messages_handle ON chat_messages (user_handle);
CREATE INDEX IF NOT EXISTS idx_chat_messages_timestamp ON chat_messages (timestamp);

INSERT INTO system_metadata (key_name, value)
VALUES ('feature_atcoder_submissions', '0')
ON CONFLICT (key_name) DO NOTHING;
