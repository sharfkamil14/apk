const express = require('express');
const pool = require('./db');
const cfg = require('./config');
const { authMiddleware } = require('./auth');
const { claimedToday } = require('./ads');

const router = express.Router();

// Всё для вкладки "Заработать": список офферволлов и состояние рекламы
router.get('/', authMiddleware, async (req, res) => {
    try {
        const stat = await claimedToday(pool, req.userId);

        const offerwalls = (Array.isArray(cfg.offerwalls) ? cfg.offerwalls : [])
            .filter((o) => o && o.name && o.url)
            .map((o, i) => ({
                id: String(o.id || i),
                kind: o.kind === 'offers' ? 'offers' : 'surveys',
                name: String(o.name),
                description: String(o.description || ''),
                url: String(o.url).split('{uid}').join(String(req.userId))
            }));

        res.json({
            offerwalls,
            ads: {
                reward: cfg.AD_REWARD,
                daily_limit: cfg.AD_DAILY_LIMIT,
                left_today: Math.max(cfg.AD_DAILY_LIMIT - stat.n, 0)
            }
        });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

module.exports = router;
