#!/bin/bash
# Сборка, запуск и снимок экрана приложения на симуляторе.
#
# Запуск:
#   scripts/simulator.sh [имя симулятора] [путь к снимку]
#
# По умолчанию: iPhone 16 Pro и /tmp/gamecat.png.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-iPhone 16 Pro}"
SHOT="${2:-/tmp/gamecat.png}"
BUNDLE="com.brikalov.gamecat"
DERIVED="$ROOT/.dd"

cd "$ROOT"

echo "==> Проект приложения"
xcodegen generate

echo "==> Сборка"
xcodebuild -scheme GameCat \
  -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath "$DERIVED" \
  build | tail -3

APP="$DERIVED/Build/Products/Debug-iphonesimulator/GameCat.app"
if [ ! -d "$APP" ]; then
  echo "Приложение не собрано: $APP не найден" >&2
  exit 1
fi

echo "==> Установка"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null 2>&1 || true
xcrun simctl install "$DEVICE" "$APP"

echo "==> Запуск"
xcrun simctl launch "$DEVICE" "$BUNDLE" || true

sleep 3
echo "==> Снимок экрана: $SHOT"
xcrun simctl io "$DEVICE" screenshot "$SHOT" >/dev/null
echo "Готово: $SHOT"
