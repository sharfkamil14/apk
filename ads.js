const express = require('express');
const crypto = require('crypto');
const pool = require('./db');
const cfg = require('./config');
const { authMiddleware } = require('./auth');

const router = express.Router();

// Награда за рекламу выдаётся только по сессии, созданной сервером:
// старт -> просмотр (не быстрее AD_MIN_SECONDS) -> получение награды, один раз.
// Плюс дневной лимит и пауза между наградами.

async function claimedToday(db, userId) {
    const r = await db.query(
        `SELECT COUNT(*)::int AS n, MAX(claimed_at) AS last
         FROM ad_sessions
         WHERE user_id = $1 AND claimed_at IS NOT NULL AND claimed_at > NOW() - INTERVAL '24 hours'`,
        [userId]
    );
    return r.rows[0];
}

router.post('/start', authMiddleware, async (req, res) => {
    try {
        const u = await pool.query('SELECT is_banned FROM users WHERE id = $1', [req.userId]);
        if (u.rows.length === 0) return res.status(404).json({ error: 'Пользователь не найден' });
        if (u.rows[0].is_banned) return res.status(403).json({ error: 'Аккаунт заблокирован' });

        const stat = await claimedToday(pool, req.userId);
        if (stat.n >= cfg.AD_DAILY_LIMIT) {
            return res.status(429).json({ error: 'Лимит рекламы на сегодня исчерпан. Приходи завтра!' });
        }
        if (stat.last) {
            const wait = cfg.AD_COOLDOWN_SECONDS - (Date.now() - new Date(stat.last).getTime()) / 1000;
            if (wait > 0) {
                return res.status(429).json({ error: `Подожди ещё ${Math.ceil(wait)} сек.` });
            }
        }

        const token = crypto.randomBytes(16).toString('hex');
        await pool.query('INSERT INTO ad_sessions (user_id, token) VALUES ($1, $2)', [req.userId, token]);
        res.json({ token, reward: cfg.AD_REWARD });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/claim', authMiddleware, async (req, res) => {
    const token = req.body && req.body.token;
    if (typeof token !== 'string' || token.length > 64) {
        return res.status(400).json({ error: 'Неверный запрос' });
    }

    const client = await pool.connect();
    try {
        await client.query('BEGIN');

        // Блокируем пользователя, чтобы параллельные запросы шли по очереди
        const u = await client.query('SELECT is_banned FROM users WHERE id = $1 FOR UPDATE', [req.userId]);
        if (u.rows.length === 0 || u.rows[0].is_banned) throw new Error('Недоступно');

        const stat = await claimedToday(client, req.userId);
        if (stat.n >= cfg.AD_DAILY_LIMIT) throw new Error('Лимит рекламы на сегодня исчерпан');

        const s = await client.query(
            `UPDATE ad_sessions SET claimed_at = NOW()
             WHERE token = $1 AND user_id = $2 AND claimed_at IS NULL
               AND created_at > NOW() - INTERVAL '10 minutes'
               AND created_at <= NOW() - make_interval(secs => $3)
             RETURNING id`,
            [token, req.userId, cfg.AD_MIN_SECONDS]
        );
        if (s.rows.length === 0) throw new Error('Награда недоступна: реклама не досмотрена или уже получена');

        await client.query(
            `INSERT INTO transactions (user_id, tx_id, amount, type, source)
             VALUES ($1, $2, $3, 'ad', 'ads')`,
            [req.userId, `ad_${s.rows[0].id}`, cfg.AD_REWARD]
        );
        await client.query(
            `UPDATE users SET balance = balance + $1, total_earned = total_earned + $1 WHERE id = $2`,
            [cfg.AD_REWARD, req.userId]
        );

        await client.query('COMMIT');
        res.json({ success: true, reward: cfg.AD_REWARD });
    } catch (err) {
        await client.query('ROLLBACK');
        res.status(400).json({ error: err.message });
    } finally {
        client.release();
    }
});

module.exports = { router, claimedToday };
