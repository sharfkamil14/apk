require('dotenv').config();
const path = require('path');
const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { router: authRouter } = require('./auth');
const postbackRouter = require('./postback');
const walletRouter = require('./wallet');
const adminRouter = require('./admin');
const { router: adsRouter } = require('./ads');
const earnRouter = require('./earn');

const app = express();

// За прокси Render: нужно для req.protocol (подпись BitLabs) и IP в rate limit
app.set('trust proxy', 1);

app.use(helmet());
app.use(express.json({ limit: '10kb' }));

app.use((req, res, next) => {
    console.log(`[${new Date().toISOString()}] ${req.method} ${req.path}`);
    next();
});

const authLimiter = rateLimit({
    windowMs: 15 * 60 * 1000,
    max: 30,
    standardHeaders: true,
    legacyHeaders: false,
    message: { error: 'Слишком много попыток, попробуй позже' }
});

app.get('/', (req, res) => {
    res.json({ app: 'SharflikCoin', status: 'running', version: '2.0.0' });
});

app.use('/api/auth', authLimiter, authRouter);
app.use('/api/wallet', walletRouter);
app.use('/api/earn', earnRouter);
app.use('/api/ads', adsRouter);
app.use('/postback', postbackRouter);
app.use('/admin', adminRouter);

// Веб-панель администратора для выплат: https://ДОМЕН/panel/
app.use('/panel', express.static(path.join(__dirname, 'public')));

app.use((req, res) => {
    res.status(404).json({ error: 'Not found' });
});

app.use((err, req, res, next) => {
    console.error('[SharflikCoin] Error:', err);
    res.status(err.status || 500).json({ error: 'Internal server error' });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`SharflikCoin backend running on port ${PORT}`);
});
