# Общая сборка и проверка отчёта. Вызывается из scripts/{scenarios,screenshots}.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${1:-iPhone 16 Pro}"
BUNDLE=com.brikalov.gamecat.scenarios
CONFIG="${GAMECAT_CONFIG:-Debug}"
DERIVED="$ROOT/.dd-scenarios-$CONFIG"
SEED="${GAMECAT_SEED:-1}"

prepare_scenarios() {
  cd "$ROOT"
  xcodegen generate >/dev/null
  xcodebuild -scheme GameCat -configuration "$CONFIG" -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath "$DERIVED" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE" \
    ASSETCATALOG_COMPILER_APPICON_NAME=QAIcon INFOPLIST_KEY_CFBundleDisplayName="GameCat QA" build | awk '/error:|warning:|BUILD (SUCCEEDED|FAILED)/'
  local app="$DERIVED/Build/Products/$CONFIG-iphonesimulator/GameCat.app"
  [[ "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" == "$BUNDLE" ]]
  xcrun simctl bootstatus "$DEVICE" -b >/dev/null
  xcrun simctl install "$DEVICE" "$app"
  CONTAINER="$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data)"
  [[ "$CONTAINER" == /* && "$CONTAINER" != / && -d "$CONTAINER/Documents" ]]
}

run_scenario() {
  local scenario="$1" token result expected report
  token="$(uuidgen)"
  result="$CONTAINER/Documents/scenario-results.txt"
  expected="$token $scenario seed=$SEED fixture=1"
  echo "==> $DEVICE / $scenario"
  local deadline=$((SECONDS + 300))
  # Дополнительные флаги запуска, например увеличенный размер текста.
  local extra=()
  if [[ -n "${GAMECAT_EXTRA_ARGS:-}" ]]; then read -r -a extra <<<"$GAMECAT_EXTRA_ARGS"; fi
  SIMCTL_CHILD_GAMECAT_RUN_ID="$token" python3 - "$DEVICE" "$BUNDLE" "$scenario" "$SEED" ${extra[@]+"${extra[@]}"} <<'PYTHON'
import subprocess
import sys

device, bundle, scenario, seed, *extra = sys.argv[1:]
try:
    result = subprocess.run([
        "xcrun", "simctl", "launch", "--terminate-running-process", device, bundle,
        "-scenario", scenario, "-seed", seed, *extra
    ], timeout=300)
except subprocess.TimeoutExpired:
    sys.exit(f"Таймаут запуска {scenario} на {device}")
sys.exit(result.returncode)
PYTHON
  while (( SECONDS < deadline )); do
    if [[ -f "$result" ]]; then
      report="$(cat "$result")"
      if [[ "${report%%$'\n'*}" == "$expected" ]]; then
        printf '%s\n' "$report"
        grep -Fxq "сценарий $scenario: OK (сценарий закончился)" <<< "$report"
        return
      fi
    fi
    sleep 0.3
  done
  echo "Нет отчёта для $expected" >&2
  return 1
}
