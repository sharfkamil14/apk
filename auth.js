const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const pool = require('./db');
require('dotenv').config();

const router = express.Router();

const USERNAME_RE = /^[A-Za-z0-9_]{3,30}$/;

function signToken(userId) {
    return jwt.sign({ userId }, process.env.JWT_SECRET, { expiresIn: '30d' });
}

router.post('/register', async (req, res) => {
    const { username, password, email } = req.body || {};

    if (typeof username !== 'string' || typeof password !== 'string') {
        return res.status(400).json({ error: 'Логин и пароль обязательны' });
    }
    if (!USERNAME_RE.test(username)) {
        return res.status(400).json({ error: 'Логин: 3-30 символов, латиница, цифры, _' });
    }
    if (password.length < 6 || password.length > 100) {
        return res.status(400).json({ error: 'Пароль от 6 до 100 символов' });
    }

    try {
        const hash = await bcrypt.hash(password, 10);
        const result = await pool.query(
            `INSERT INTO users (username, password_hash, email)
             VALUES ($1, $2, $3) RETURNING id, username, balance, total_earned`,
            [username, hash, typeof email === 'string' && email ? email : null]
        );
        const user = result.rows[0];
        res.json({ token: signToken(user.id), user });
    } catch (err) {
        if (err.code === '23505') {
            return res.status(400).json({ error: 'Такой логин уже занят' });
        }
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

router.post('/login', async (req, res) => {
    const { username, password } = req.body || {};
    if (typeof username !== 'string' || typeof password !== 'string') {
        return res.status(400).json({ error: 'Неверные данные' });
    }

    try {
        const result = await pool.query('SELECT * FROM users WHERE username = $1', [username]);
        if (result.rows.length === 0) {
            return res.status(401).json({ error: 'Неверный логин или пароль' });
        }

        const user = result.rows[0];
        const valid = await bcrypt.compare(password, user.password_hash);
        if (!valid) {
            return res.status(401).json({ error: 'Неверный логин или пароль' });
        }
        if (user.is_banned) {
            return res.status(403).json({ error: 'Аккаунт заблокирован' });
        }

        res.json({
            token: signToken(user.id),
            user: {
                id: user.id,
                username: user.username,
                balance: user.balance,
                total_earned: user.total_earned
            }
        });
    } catch (err) {
        console.error(err);
        res.status(500).json({ error: 'Ошибка сервера' });
    }
});

function authMiddleware(req, res, next) {
    const header = req.headers.authorization;
    if (!header) return res.status(401).json({ error: 'Нет токена' });

    const token = header.split(' ')[1];
    try {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        req.userId = decoded.userId;
        next();
    } catch (err) {
        return res.status(401).json({ error: 'Невалидный токен' });
    }
}

module.exports = { router, authMiddleware };
