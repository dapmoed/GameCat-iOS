#!/bin/bash
# Только отдельная Release-установка на подключённом iPhone.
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
device_scenario() {
  local scenario="$1" token result deadline
  token="$(uuidgen)"
  result="$OUT/$scenario-$token.txt"
  deadline=$((SECONDS + 300))
  # Дополнительные флаги запуска, например увеличенный размер текста.
  local extra=()
  if [[ -n "${GAMECAT_DEVICE_ARGS:-}" ]]; then read -r -a extra <<<"$GAMECAT_DEVICE_ARGS"; fi
  DEVICECTL_CHILD_GAMECAT_RUN_ID="$token" xcrun devicectl device process launch --timeout 30 \
    --terminate-existing --device "$DEVICE" "$BUNDLE" -- -scenario "$scenario" -seed 1 "${extra[@]}"
  while (( SECONDS < deadline )); do
    sleep 2
    if xcrun devicectl device copy from --timeout 15 --device "$DEVICE" \
      --domain-type appDataContainer --domain-identifier "$BUNDLE" \
      --source Documents/scenario-results.txt --destination "$result.tmp" >"$OUT/copy.log" 2>&1; then
      mv "$result.tmp" "$result"
      if [[ "$(head -1 "$result")" == "$token $scenario seed=1 fixture=1" ]]; then
        cat "$result"
        grep -Fxq "сценарий $scenario: OK (сценарий закончился)" "$result"
        if [[ "$scenario" == "benchmark" ]]; then
          for phase in menu fight burst; do grep -Eq "^PERF $phase frames=[1-9]" "$result"; done
          grep -Fxq "OK: 20 серий по 6 находок" "$result"
        fi
        return
      fi
    fi
  done
  echo "Нет отчёта $scenario" >&2
  return 1
}
for _ in {1..10}; do device_scenario startup; done
for scenario in benchmark resources replay bothChapters resumeAnnex; do device_scenario "$scenario"; done
# Доступность: подписи, размеры касания, объявления VoiceOver.
if [[ "${GAMECAT_DEVICE_ACCESSIBILITY:-0}" == "1" ]]; then
  device_scenario accessibility
  GAMECAT_DEVICE_ARGS="-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL" \
    device_scenario accessibility
fi
