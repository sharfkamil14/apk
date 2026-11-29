#!/usr/bin/env bash
# Готовит Android-часть Flutter-проекта перед сборкой APK (запускается в GitHub Actions).
# Делает: создаёт папку android, даёт доступ в интернет, ставит название и иконку,
# а если задана переменная YANDEX_AD_UNIT_ID, подключает рекламу Яндекса.
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"

flutter create --platforms=android --org com.sharflik --project-name sharflikcoin "$TMP/shell" > /dev/null
rm -rf "$APP_DIR/android"
cp -r "$TMP/shell/android" "$APP_DIR/android"

ADS=0
if [ -n "${YANDEX_AD_UNIT_ID:-}" ]; then ADS=1; fi

python3 - "$APP_DIR" "$ADS" <<'PY'
import os
import re
import sys

app, ads = sys.argv[1], sys.argv[2] == '1'

# --- AndroidManifest: интернет, открытие ссылок, название ---
mp = os.path.join(app, 'android/app/src/main/AndroidManifest.xml')
s = open(mp, encoding='utf-8').read()

if 'android.permission.INTERNET' not in s:
    s = s.replace(
        '<application',
        '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
        1,
    )

view_https = (
    '<intent>'
    '<action android:name="android.intent.action.VIEW"/>'
    '<data android:scheme="https"/>'
    '</intent>'
)
if 'android:scheme="https"' not in s:
    if '<queries>' in s:
        s = s.replace('<queries>', '<queries>\n        ' + view_https, 1)
    else:
        s = s.replace('<application', '<queries>' + view_https + '</queries>\n    <application', 1)

s = re.sub(r'android:label="[^"]*"', 'android:label="SharflikCoin"', s, count=1)
open(mp, 'w', encoding='utf-8').write(s)
print('manifest ok')

# --- Реклама Яндекса требует более новый minSdk ---
if ads:
    for name in ('build.gradle.kts', 'build.gradle'):
        p = os.path.join(app, 'android/app', name)
        if not os.path.exists(p):
            continue
        t = open(p, encoding='utf-8').read()
        t2 = re.sub(
            r'(minSdk(?:Version)?)(\s*=\s*|\s+)flutter\.minSdkVersion',
            lambda m: m.group(1) + m.group(2) + '26',
            t,
        )
        if t2 != t:
            open(p, 'w', encoding='utf-8').write(t2)
            print('minSdk -> 26 in', name)
PY

# --- Иконка приложения ---
for d in mdpi hdpi xhdpi xxhdpi xxxhdpi; do
  dest="$APP_DIR/android/app/src/main/res/mipmap-$d"
  if [ -d "$dest" ]; then
    cp "$APP_DIR/tool/icons/ic_launcher_$d.png" "$dest/ic_launcher.png"
  fi
done
echo "icons ok"

# --- Реклама (по желанию) ---
if [ "$ADS" = "1" ]; then
  (cd "$APP_DIR" && flutter pub add yandex_mobileads)
  cp "$APP_DIR/tool/ads_yandex.dart.txt" "$APP_DIR/lib/ads_impl.dart"
  echo "ads enabled"
fi
