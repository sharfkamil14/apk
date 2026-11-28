const express = require('express');
const pool = require('./db');
const { authMiddleware } = require('./auth');
require('dotenv').config();

const router = express.Router();
const MIN_WITHDRAW = Number(process.env.MIN_WITHDRAW) || 1;

router.get('/balance', authMiddleware, async (req, res) => {
    try {
        const result = await pool.query(
            'SELECT id, username, balance, total_earned FROM users WHERE id = $1',
            [req.userId]
        );
        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'Пользователь не найден' });
        }
        res.json(result.rows[0]);
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.get('/history', authMiddleware, async (req, res) => {
    try {
        const result = await pool.query(
            `SELECT id, amount, type, source, created_at
             FROM transactions WHERE user_id = $1
             ORDER BY created_at DESC, id DESC LIMIT 50`,
            [req.userId]
        );
        res.json(result.rows);
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/withdraw', authMiddleware, async (req, res) => {
    const amount = Math.round(Number(req.body && req.body.amount) * 100) / 100;
    const method = req.body && req.body.method;
    const wallet = req.body && req.body.wallet;

    if (!Number.isFinite(amount) || amount <= 0) {
        return res.status(400).json({ error: 'Неверная сумма' });
    }
    if (amount < MIN_WITHDRAW) {
        return res.status(400).json({ error: `Минимум ${MIN_WITHDRAW} SharflikCoin` });
    }
    if (typeof method !== 'string' || typeof wallet !== 'string' ||
        !method.trim() || !wallet.trim() || method.length > 50 || wallet.length > 255) {
        return res.status(400).json({ error: 'Укажи метод и кошелёк' });
    }

    const client = await pool.connect();
    try {
        await client.query('BEGIN');

        const userRes = await client.query(
            'SELECT balance, is_banned FROM users WHERE id = $1 FOR UPDATE',
            [req.userId]
        );
        if (userRes.rows.length === 0) throw new Error('Пользователь не найден');
        if (userRes.rows[0].is_banned) throw new Error('Аккаунт заблокирован');
        if (parseFloat(userRes.rows[0].balance) < amount) throw new Error('Недостаточно средств');

        const pendingRes = await client.query(
            `SELECT id FROM withdrawals WHERE user_id = $1 AND status = 'pending'`,
            [req.userId]
        );
        if (pendingRes.rows.length > 0) throw new Error('У тебя уже есть заявка в обработке');

        await client.query('UPDATE users SET balance = balance - $1 WHERE id = $2', [amount, req.userId]);

        const w = await client.query(
            `INSERT INTO withdrawals (user_id, amount, method, wallet, status)
             VALUES ($1, $2, $3, $4, 'pending') RETURNING id`,
            [req.userId, amount, method.trim(), wallet.trim()]
        );
        const id = w.rows[0].id;

        await client.query(
            `INSERT INTO transactions (user_id, tx_id, amount, type, source)
             VALUES ($1, $2, $3, 'withdrawal', 'wallet')`,
            [req.userId, `wd_${id}`, -amount]
        );

        await client.query('COMMIT');
        res.json({
            success: true,
            withdrawalId: id,
            message: 'Заявка создана. Ожидайте обработки (до 24 часов).'
        });
    } catch (err) {
        await client.query('ROLLBACK');
        res.status(400).json({ error: err.message });
    } finally {
        client.release();
    }
});

router.get('/withdrawals', authMiddleware, async (req, res) => {
    try {
        const result = await pool.query(
            `SELECT id, amount, method, wallet, status, created_at, processed_at
             FROM withdrawals WHERE user_id = $1 ORDER BY created_at DESC LIMIT 20`,
            [req.userId]
        );
        res.json(result.rows);
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

module.exports = router;
