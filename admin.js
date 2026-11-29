const express = require('express');
const crypto = require('crypto');
const pool = require('./db');
require('dotenv').config();

const router = express.Router();

const STATUSES = ['pending', 'approved', 'rejected'];

function adminAuth(req, res, next) {
    const key = String(req.headers['x-admin-key'] || '');
    const expected = String(process.env.ADMIN_KEY || '');
    const a = Buffer.from(key);
    const b = Buffer.from(expected);
    if (!expected || a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
        return res.status(403).json({ error: 'Forbidden' });
    }
    next();
}

router.get('/withdrawals', adminAuth, async (req, res) => {
    const status = STATUSES.includes(req.query.status) ? req.query.status : 'pending';
    try {
        const result = await pool.query(
            `SELECT w.id, w.amount, w.method, w.wallet, w.bank, w.status, w.admin_note,
                    w.created_at, w.processed_at, u.username, u.email
             FROM withdrawals w JOIN users u ON u.id = w.user_id
             WHERE w.status = $1 ORDER BY w.created_at ASC`,
            [status]
        );
        res.json(result.rows);
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/withdrawals/:id/approve', adminAuth, async (req, res) => {
    const id = parseInt(req.params.id, 10);
    if (!Number.isInteger(id)) return res.status(400).json({ error: 'Bad id' });
    const note = req.body && req.body.note;

    try {
        const result = await pool.query(
            `UPDATE withdrawals SET status = 'approved', processed_at = NOW(), admin_note = $1
             WHERE id = $2 AND status = 'pending' RETURNING *`,
            [note || null, id]
        );
        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'Заявка не найдена или уже обработана' });
        }
        res.json({ success: true, withdrawal: result.rows[0] });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/withdrawals/:id/reject', adminAuth, async (req, res) => {
    const id = parseInt(req.params.id, 10);
    if (!Number.isInteger(id)) return res.status(400).json({ error: 'Bad id' });
    const note = req.body && req.body.note;

    const client = await pool.connect();
    try {
        await client.query('BEGIN');

        const result = await client.query(
            `UPDATE withdrawals SET status = 'rejected', processed_at = NOW(), admin_note = $1
             WHERE id = $2 AND status = 'pending' RETURNING *`,
            [note || 'Отклонено администратором', id]
        );
        if (result.rows.length === 0) throw new Error('Заявка не найдена или уже обработана');

        const w = result.rows[0];
        await client.query('UPDATE users SET balance = balance + $1 WHERE id = $2', [w.amount, w.user_id]);
        await client.query(
            `INSERT INTO transactions (user_id, tx_id, amount, type, source)
             VALUES ($1, $2, $3, 'refund', 'sbp')`,
            [w.user_id, `wd_refund_${w.id}`, w.amount]
        );

        await client.query('COMMIT');
        res.json({ success: true, refunded: w.amount });
    } catch (err) {
        await client.query('ROLLBACK');
        res.status(400).json({ error: err.message });
    } finally {
        client.release();
    }
});

router.get('/users', adminAuth, async (req, res) => {
    try {
        const result = await pool.query(
            `SELECT id, username, email, balance, total_earned, is_banned, created_at
             FROM users ORDER BY created_at DESC LIMIT 100`
        );
        res.json(result.rows);
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/users/:id/ban', adminAuth, async (req, res) => {
    const id = parseInt(req.params.id, 10);
    if (!Number.isInteger(id)) return res.status(400).json({ error: 'Bad id' });

    try {
        await pool.query('UPDATE users SET is_banned = $1 WHERE id = $2', [req.body && req.body.banned === true, id]);
        res.json({ success: true });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

module.exports = router;
