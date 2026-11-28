require('dotenv').config();
const express = require('express');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const { router: authRouter } = require('./auth');
const postbackRouter = require('./postback');
const walletRouter = require('./wallet');
const adminRouter = require('./admin');

const app = express();

// За nginx/прокси: нужно для корректных req.protocol (подпись BitLabs) и IP в rate limit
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
    res.json({ app: 'SharflikCoin', status: 'running', version: '1.1.0' });
});

app.use('/api/auth', authLimiter, authRouter);
app.use('/api/wallet', walletRouter);
app.use('/postback', postbackRouter);
app.use('/admin', adminRouter);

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
