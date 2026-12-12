#!/bin/bash
# bash scripts/screenshots.sh [устройство] [каталог снимков]
source "$(dirname "$0")/scenario-common.sh"
OUT="${2:-$ROOT/docs/screenshots}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
prepare_scenarios
slug="$(echo "$DEVICE" | tr ' ' '-' | tr -cd '[:alnum:]-')"
for name in Menu Battle Upgrade Victory Defeat; do
  run_scenario "shot$name"
  suffix="$(echo "$name" | tr '[:upper:]' '[:lower:]')"
  xcrun simctl io "$DEVICE" screenshot "$OUT/$slug-$suffix.png"
done
xcrun simctl terminate "$DEVICE" "$BUNDLE"
