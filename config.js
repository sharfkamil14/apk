require('dotenv').config();

function num(v, d) {
    if (v === undefined || v === '') return d;
    const n = Number(v);
    return Number.isFinite(n) ? n : d;
}

function parseJson(v, d) {
    if (!v) return d;
    try {
        return JSON.parse(v);
    } catch (e) {
        console.error('[config] Невалидный JSON в переменной окружения:', e.message);
        return d;
    }
}

const cfg = {
    // Сколько рублей стоит 1 USD (сети платят нам в долларах)
    USD_RUB: num(process.env.USD_RUB, 90),
    // Какую долю от выплаты сети получает пользователь (0.5 = 50%)
    USER_SHARE: num(process.env.USER_SHARE, 0.5),
    // Минимальный вывод по СБП, руб.
    MIN_WITHDRAW: num(process.env.MIN_WITHDRAW_RUB, 100),
    // Реклама
    AD_REWARD: num(process.env.AD_REWARD_RUB, 0.2),
    AD_DAILY_LIMIT: num(process.env.AD_DAILY_LIMIT, 20),
    AD_MIN_SECONDS: num(process.env.AD_MIN_SECONDS, 10),
    AD_COOLDOWN_SECONDS: num(process.env.AD_COOLDOWN_SECONDS, 30),
    // Ключи для постбеков сетей: {"ayet":"секрет","cpx":"секрет"}
    postbackKeys: parseJson(process.env.POSTBACK_KEYS, {}),
    // Список офферволлов для приложения (см. README)
    offerwalls: parseJson(process.env.OFFERWALLS, [])
};

// Доллары от сети -> рубли пользователю (в копейках, вниз)
cfg.usdToRub = function usdToRub(usd) {
    return Math.floor(Math.abs(usd) * cfg.USD_RUB * cfg.USER_SHARE * 100) / 100;
};

module.exports = cfg;
