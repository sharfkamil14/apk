-- Для базы, которая уже создана по старому db.sql. Можно запускать повторно.

ALTER TABLE transactions ADD COLUMN IF NOT EXISTS usd NUMERIC(12, 4);
ALTER TABLE withdrawals ADD COLUMN IF NOT EXISTS bank VARCHAR(50);

CREATE TABLE IF NOT EXISTS ad_sessions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id),
    token VARCHAR(64) UNIQUE NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT NOW(),
    claimed_at TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ad_sessions_user ON ad_sessions(user_id, claimed_at);
