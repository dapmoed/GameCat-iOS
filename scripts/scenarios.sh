#!/bin/bash
# Проверка приложения на симуляторе: сценарии на настоящем интерфейсе.
#
# Запуск:
#   scripts/scenarios.sh [имя симулятора]
#
# Каждый сценарий запускается как отдельный запуск приложения, результат
# читается из файла `scenario-results.txt` в контейнере приложения.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEVICE="${1:-iPhone 16 Pro}"
BUNDLE="com.brikalov.gamecat"
DERIVED="$ROOT/.dd"
SCENARIOS=(menu pause profile lockedRoom fullGame restart defeat)
FAILED=0

cd "$ROOT"

echo "==> Сборка"
xcodegen generate >/dev/null
xcodebuild -scheme GameCat \
  -destination "platform=iOS Simulator,name=$DEVICE" \
  -derivedDataPath "$DERIVED" \
  build | tail -2

APP="$DERIVED/Build/Products/Debug-iphonesimulator/GameCat.app"
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null 2>&1 || true
xcrun simctl install "$DEVICE" "$APP" || exit 1

for scenario in "${SCENARIOS[@]}"; do
  echo
  echo "==> Сценарий: $scenario"
  xcrun simctl terminate "$DEVICE" "$BUNDLE" 2>/dev/null || true
  # Профиль хранится в контейнере приложения: для проверки закрытых комнат
  # ставим приложение заново, чтобы профиль был пустым.
  if [ "$scenario" = "lockedRoom" ]; then
    xcrun simctl uninstall "$DEVICE" "$BUNDLE" 2>/dev/null || true
    xcrun simctl install "$DEVICE" "$APP" || true
  fi
  rm -f "$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data 2>/dev/null)/Documents/scenario-results.txt" 2>/dev/null || true

  # Зерно партии фиксировано: проверка должна повторяться.
  xcrun simctl launch "$DEVICE" "$BUNDLE" -scenario "$scenario" -seed 1 >/dev/null 2>&1

  # Ждём отчёт: сценарий пишет его, когда заканчивается.
  container="$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data 2>/dev/null)"
  result=""
  for _ in $(seq 1 150); do
    sleep 2
    if [ -f "$container/Documents/scenario-results.txt" ]; then
      result="$(cat "$container/Documents/scenario-results.txt")"
      break
    fi
  done

  if [ -z "$result" ]; then
    echo "ТАЙМАУТ: сценарий $scenario не отчитался за 300 с"
    FAILED=1
    continue
  fi

  echo "$result"
  if echo "$result" | grep -q "FAIL\|ТАЙМАУТ"; then
    FAILED=1
  fi
done

echo
if [ "$FAILED" -eq 0 ]; then
  echo "Все сценарии прошли."
else
  echo "Есть непрошедшие сценарии."
fi
exit "$FAILED"
