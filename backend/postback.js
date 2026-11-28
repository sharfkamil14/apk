const express = require('express');
const crypto = require('crypto');
const pool = require('./db');
require('dotenv').config();

const router = express.Router();

function safeEqual(a, b) {
    const x = Buffer.from(String(a));
    const y = Buffer.from(String(b));
    return x.length === y.length && crypto.timingSafeEqual(x, y);
}

// BitLabs: HMAC-SHA1 от URL без параметра hash (hash должен быть последним)
function verifyBitLabsHash(fullUrl, secret) {
    if (!secret) return false;
    const i = fullUrl.lastIndexOf('&hash=');
    if (i === -1) return false;
    const base = fullUrl.slice(0, i);
    const received = fullUrl.slice(i + 6);
    const calculated = crypto.createHmac('sha1', secret).update(base).digest('hex');
    return safeEqual(calculated, received);
}

// Атомарно: запись в transactions + изменение баланса. false = дубликат.
async function applyTx({ userId, txId, amount, type, source }) {
    const client = await pool.connect();
    try {
        await client.query('BEGIN');
        const ins = await client.query(
            `INSERT INTO transactions (user_id, tx_id, amount, type, source)
             VALUES ($1, $2, $3, $4, $5) ON CONFLICT (tx_id) DO NOTHING RETURNING id`,
            [userId, txId, amount, type, source]
        );
        if (ins.rows.length === 0) {
            await client.query('ROLLBACK');
            return false;
        }
        if (amount >= 0) {
            await client.query(
                `UPDATE users SET balance = balance + $1, total_earned = total_earned + $1 WHERE id = $2`,
                [amount, userId]
            );
        } else {
            // возврат: баланс не уходит в минус
            await client.query(
                `UPDATE users SET balance = GREATEST(balance + $1, 0) WHERE id = $2`,
                [amount, userId]
            );
        }
        await client.query('COMMIT');
        return true;
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
}

function handleError(res, err) {
    if (err.code === '23503') return res.status(400).send('Unknown user');
    console.error('[SharflikCoin] DB error:', err);
    return res.status(500).send('Internal Error');
}

router.get('/bitlabs', async (req, res) => {
    const fullUrl = `${req.protocol}://${req.get('host')}${req.originalUrl}`;

    if (!verifyBitLabsHash(fullUrl, process.env.BITLABS_SECRET)) {
        console.warn('[SharflikCoin] Invalid BitLabs hash');
        return res.status(403).send('Invalid signature');
    }

    const userId = parseInt(req.query.uid || req.query.user_id, 10);
    const rawTx = req.query.tx || req.query.transaction_id;
    const value = Number(req.query.val || req.query.value);
    const activityType = String(req.query.type || 'COMPLETE').toUpperCase();

    if (!Number.isInteger(userId) || !rawTx || !Number.isFinite(value) || value === 0) {
        return res.status(400).send('Missing params');
    }

    try {
        if (activityType === 'RECONCILIATION') {
            await applyTx({
                userId,
                txId: `bitlabs_rev_${rawTx}`,
                amount: -Math.abs(value),
                type: 'reversal',
                source: 'bitlabs'
            });
            return res.status(200).send('OK');
        }

        await applyTx({
            userId,
            txId: `bitlabs_${rawTx}`,
            amount: Math.abs(value),
            type: 'reward',
            source: 'bitlabs'
        });
        res.status(200).send('OK');
    } catch (err) {
        handleError(res, err);
    }
});

// Универсальный постбек. Сеть обязана передавать ?key=GENERIC_SECRET
router.get('/generic', async (req, res) => {
    const secret = process.env.GENERIC_SECRET;
    if (!secret || !safeEqual(req.query.key || '', secret)) {
        return res.status(403).send('Forbidden');
    }

    const userId = parseInt(req.query.user_id || req.query.subid, 10);
    const rawTx = req.query.tx_id || req.query.transaction_id || req.query.click_id;
    const value = Number(req.query.amount || req.query.reward);

    if (!Number.isInteger(userId) || !rawTx || !Number.isFinite(value) || value <= 0) {
        return res.status(400).send('Missing params');
    }

    try {
        await applyTx({
            userId,
            txId: `generic_${rawTx}`,
            amount: value,
            type: 'reward',
            source: 'generic'
        });
        res.status(200).send('OK');
    } catch (err) {
        handleError(res, err);
    }
});

module.exports = router;
