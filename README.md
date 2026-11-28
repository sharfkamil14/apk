# SharflikCoin

- `backend/` — Node.js + PostgreSQL (исправленная версия)
- `app/` — Flutter-клиент (Android)
- `.github/workflows/build-apk.yml` — сборка APK в GitHub Actions

## Бэкенд

```bash
createdb sharflikcoin
psql sharflikcoin < backend/db.sql
cd backend
cp .env.example .env    # заполни значения
npm install
npm start
```

Бэкенд должен быть доступен по **HTTPS** (иначе Android блокирует запросы приложения).

Постбеки:
- BitLabs: `https://домен/postback/bitlabs?uid={UID}&tx={TX}&val={VALUE}&type={TYPE}&hash={HASH}` (hash — последним параметром)
- Другие сети: `https://домен/postback/generic?key=GENERIC_SECRET&user_id=..&amount=..&tx_id=..`

Если уже есть БД со старой схемой:
```sql
ALTER TABLE users ADD CONSTRAINT balance_nonneg CHECK (balance >= 0);
```

## Сборка APK (без установки Flutter)

1. Залей папку проекта в репозиторий GitHub.
2. Settings → Secrets and variables → Actions → вкладка **Variables** → добавь:
   - `API_URL` — адрес бэкенда, например `https://api.example.com` (без слэша в конце)
   - `BITLABS_TOKEN` — токен приложения BitLabs (для кнопки «Заработать»)
3. Вкладка **Actions** → Build APK → Run workflow.
4. Через несколько минут скачай `sharflikcoin-apk` из артефактов запуска.

APK подписан debug-ключом: для установки на телефон подходит, для Google Play нужен свой keystore.
