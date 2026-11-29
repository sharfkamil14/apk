const express = require('express');
const crypto = require('crypto');
const pool = require('./db');
const cfg = require('./config');
require('dotenv').config();

const router = express.Router();

function safeEqual(a, b) {
    const x = Buffer.from(String(a));
    const y = Buffer.from(String(b));
    return x.length === y.length && crypto.timingSafeEqual(x, y);
}

// BitLabs: HMAC-SHA1 (hex) от всего URL без параметра hash; hash идёт последним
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
async function applyTx({ userId, txId, rub, usd, type, source }) {
    const client = await pool.connect();
    try {
        await client.query('BEGIN');
        const ins = await client.query(
            `INSERT INTO transactions (user_id, tx_id, amount, usd, type, source)
             VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (tx_id) DO NOTHING RETURNING id`,
            [userId, txId, rub, usd, type, source]
        );
        if (ins.rows.length === 0) {
            await client.query('ROLLBACK');
            return false;
        }
        if (rub >= 0) {
            await client.query(
                `UPDATE users SET balance = balance + $1, total_earned = total_earned + $1 WHERE id = $2`,
                [rub, userId]
            );
        } else {
            // Возврат: баланс не уходит в минус
            await client.query(
                `UPDATE users SET balance = GREATEST(balance + $1, 0) WHERE id = $2`,
                [rub, userId]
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

// Общая обработка постбека любой сети
async function handle({ provider, userRaw, txRaw, usdRaw, reversal }, res) {
    const userId = parseInt(userRaw, 10);
    const usd = Math.abs(Number(usdRaw));
    if (!Number.isInteger(userId) || !txRaw || !Number.isFinite(usd) || usd === 0) {
        return res.status(400).send('Bad params');
    }

    const tx = String(txRaw).slice(0, 180);
    const rub = cfg.usdToRub(usd);
    if (rub === 0) return res.status(200).send('OK');

    try {
        if (reversal) {
            await applyTx({
                userId,
                txId: `${provider}_rev_${tx.replace(/^r-/, '')}`,
                rub: -rub,
                usd: -usd,
                type: 'reversal',
                source: provider
            });
        } else {
            await applyTx({
                userId,
                txId: `${provider}_${tx}`,
                rub,
                usd,
                type: 'reward',
                source: provider
            });
        }
        res.status(200).send('OK');
    } catch (err) {
        // Неизвестный пользователь: отвечаем 200, чтобы сеть не слала повторы
        if (err.code === '23503') return res.status(200).send('Unknown user');
        console.error('[SharflikCoin] DB error:', err);
        res.status(500).send('Internal Error');
    }
}

// BitLabs. В панели BitLabs URL постбека:
// https://ДОМЕН/postback/bitlabs?uid=%USER:UID%&tx=%TX%&usd=%VALUE:USD%&type=%ACTIVITY:TYPE%
router.get('/bitlabs', async (req, res) => {
    const fullUrl = `${req.protocol}://${req.get('host')}${req.originalUrl}`;

    if (!verifyBitLabsHash(fullUrl, process.env.BITLABS_SECRET)) {
        console.warn('[SharflikCoin] Invalid BitLabs hash');
        return res.status(403).send('Invalid signature');
    }

    const type = String(req.query.type || 'COMPLETE').toUpperCase();
    await handle(
        {
            provider: 'bitlabs',
            userRaw: req.query.uid,
            txRaw: req.query.tx,
            usdRaw: req.query.usd,
            reversal: type === 'RECONCILIATION'
        },
        res
    );
});

// Любая другая сеть: /postback/ИМЯ?key=СЕКРЕТ&user_id=..&tx_id=..&usd=..[&reversal=1]
// Секрет берётся из переменной POSTBACK_KEYS, например {"ayet":"секрет"}
router.get('/:provider', async (req, res) => {
    const provider = String(req.params.provider).toLowerCase().replace(/[^a-z0-9_-]/g, '');
    const key = cfg.postbackKeys[provider];
    if (!key || !safeEqual(req.query.key || '', key)) {
        return res.status(403).send('Forbidden');
    }

    const q = req.query;
    const usdRaw = q.usd ?? q.payout_usd ?? q.payout;
    const txRaw = q.tx_id ?? q.tx ?? q.transaction_id;
    const flag = String(q.reversal ?? q.is_chargeback ?? '').toLowerCase();
    const reversal =
        ['1', 'true', 'yes'].includes(flag) ||
        Number(usdRaw) < 0 ||
        String(txRaw || '').startsWith('r-');

    await handle(
        {
            provider,
            userRaw: q.user_id ?? q.uid ?? q.subid,
            txRaw,
            usdRaw,
            reversal
        },
        res
    );
});

module.exports = router;
