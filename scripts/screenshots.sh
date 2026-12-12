#!/bin/bash
# Снимки экрана приложения на симуляторе.
#
# Запуск:
#   scripts/screenshots.sh [имя симулятора] [каталог для снимков]
#
# Снимаются: меню, бой, выбор улучшения, победа, поражение. Каждый снимок —
# отдельный запуск приложения со сценарием, который доводит игру до нужного
# состояния и держит его, пока снимок не сделан.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-iPhone 16 Pro}"
OUT="${2:-$ROOT/docs/screenshots}"
BUNDLE="com.brikalov.gamecat"
DERIVED="$ROOT/.dd"

cd "$ROOT"
mkdir -p "$OUT"

if [ ! -d "$DERIVED/Build/Products/Debug-iphonesimulator/GameCat.app" ]; then
  xcodegen generate >/dev/null
  xcodebuild -scheme GameCat \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath "$DERIVED" \
    build | tail -2
fi

APP="$DERIVED/Build/Products/Debug-iphonesimulator/GameCat.app"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null 2>&1 || true
xcrun simctl install "$DEVICE" "$APP" || exit 1

slug="$(echo "$DEVICE" | tr ' ' '-' | tr -cd '[:alnum:]-')"

shot() {
  xcrun simctl io "$DEVICE" screenshot "$OUT/$slug-$1.png" >/dev/null 2>&1
  echo "снимок: $OUT/$slug-$1.png"
}

# Снимок с состояния: сценарий доводит игру до нужного места и стоит.
hold() {
  local name="$1" scenario="$2" seconds="$3"
  xcrun simctl terminate "$DEVICE" "$BUNDLE" 2>/dev/null || true
  if [ -n "$scenario" ]; then
    xcrun simctl launch "$DEVICE" "$BUNDLE" -scenario "$scenario" -seed 1 >/dev/null 2>&1
  else
    xcrun simctl launch "$DEVICE" "$BUNDLE" >/dev/null 2>&1
  fi
  sleep "$seconds"
  shot "$name"
}

# Меню: приложение открывается окном настроек.
hold menu "" 4
# Бой: партия идёт под автопилотом.
hold battle shotBattle 6
# Выбор улучшения: автопилот не выбирает улучшения сам, экран стоит.
hold upgrade shotUpgrade 14
# Победа: партия доиграна до конца.
hold victory shotVictory 30
# Поражение: кот доводится до гибели.
hold defeat shotDefeat 8

xcrun simctl terminate "$DEVICE" "$BUNDLE" 2>/dev/null || true
