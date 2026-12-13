#!/bin/bash
# Доступность на физическом iPhone: VoiceOver, увеличенный текст, объявления.
# Отдельная установка GameCat QA, профиль игры не затрагивается.
set -euo pipefail
cd "$(dirname "$0")/.."
DEVICE="${1:?Укажите UDID тестового телефона}"
BUNDLE=com.brikalov.gamecat.scenarios
DERIVED="$PWD/.dd-qa-device"
APP="$DERIVED/Build/Products/Release-iphoneos/GameCat.app"
OUT="$(mktemp -d)"
echo "Отчёты $OUT"

xcodegen generate >/dev/null
xcodebuild -configuration Release -scheme GameCat -destination "id=$DEVICE" \
  -derivedDataPath "$DERIVED" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE" \
  INFOPLIST_KEY_CFBundleDisplayName="GameCat QA" ASSETCATALOG_COMPILER_APPICON_NAME=QAIcon \
  -allowProvisioningUpdates build | awk '/error:|warning:|BUILD (SUCCEEDED|FAILED)/'
[[ "$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")" == "$BUNDLE" ]]

xcrun devicectl device info lockState --device "$DEVICE" --timeout 10 --json-output "$OUT/lock.json" >/dev/null
if [[ "$(plutil -extract result.passcodeRequired raw "$OUT/lock.json")" != false ]]; then
  echo "Устройство заблокировано, запуск невозможен" >&2
  exit 3
fi
xcrun devicectl device install app --timeout 90 --device "$DEVICE" "$APP"

# Запуск одного сценария с необязательными флагами запуска.
run_scenario() {
  local scenario="$1" token result deadline
  shift
  token="$(uuidgen)"
  result="$OUT/$scenario-$token.txt"
  deadline=$((SECONDS + 300))
  DEVICECTL_CHILD_GAMECAT_RUN_ID="$token" xcrun devicectl device process launch --timeout 30 \
    --terminate-existing --device "$DEVICE" "$BUNDLE" -- -scenario "$scenario" -seed 1 "$@" >/dev/null
  while (( SECONDS < deadline )); do
    sleep 2
    if xcrun devicectl device copy from --timeout 15 --device "$DEVICE" \
      --domain-type appDataContainer --domain-identifier "$BUNDLE" \
      --source Documents/scenario-results.txt --destination "$result.tmp" >"$OUT/copy.log" 2>&1; then
      mv "$result.tmp" "$result"
      if [[ "$(head -1 "$result")" == "$token $scenario seed=1 fixture=1" ]]; then
        cat "$result"
        grep -Fxq "сценарий $scenario: OK (сценарий закончился)" "$result"
        return
      fi
    fi
  done
  echo "Нет отчёта $scenario" >&2
  return 1
}

# VoiceOver включается на устройстве и выключается обратно.
restore_voiceover() {
  xcrun devicectl device settings voiceover --device "$DEVICE" --disable >/dev/null 2>&1 || true
}
trap restore_voiceover EXIT

# Начинаем с выключенного VoiceOver, чтобы состояние каждого прогона было известно.
restore_voiceover
sleep 3
run_scenario accessibility
xcrun devicectl device settings voiceover --device "$DEVICE" --enable
# VoiceOver поднимается не мгновенно, ждём его запуска перед проверкой.
sleep 10
run_scenario accessibility
run_scenario accessibility -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL
restore_voiceover
trap - EXIT
echo "Все сценарии прошли."
