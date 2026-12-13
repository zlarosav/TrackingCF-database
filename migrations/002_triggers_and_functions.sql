-- Migration 002: Triggers and timestamp maintenance functions

CREATE OR REPLACE FUNCTION touch_users_last_updated()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_updated = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION touch_user_stats_last_calculated()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_calculated = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION touch_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_users_last_updated ON users;
CREATE TRIGGER trg_users_last_updated
BEFORE UPDATE ON users
FOR EACH ROW EXECUTE FUNCTION touch_users_last_updated();

DROP TRIGGER IF EXISTS trg_user_stats_last_calculated ON user_stats;
CREATE TRIGGER trg_user_stats_last_calculated
BEFORE UPDATE ON user_stats
FOR EACH ROW EXECUTE FUNCTION touch_user_stats_last_calculated();

DROP TRIGGER IF EXISTS trg_contests_updated_at ON contests;
CREATE TRIGGER trg_contests_updated_at
BEFORE UPDATE ON contests
FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

DROP TRIGGER IF EXISTS trg_system_metadata_updated_at ON system_metadata;
CREATE TRIGGER trg_system_metadata_updated_at
BEFORE UPDATE ON system_metadata
FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
