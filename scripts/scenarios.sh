#!/bin/bash
# bash scripts/scenarios.sh [устройство] [имена сценариев в нужном порядке]
source "$(dirname "$0")/scenario-common.sh"
prepare_scenarios
if (( $# )); then shift; fi
if (( ! $# )); then
  set -- lockedRoom unlock menu pause profile fullGame restart defeat
fi
for scenario in "$@"; do
  case "$scenario" in
    unlock) run_scenario unlockKitchen; run_scenario resumePantry ;;
    menu|pause|profile|lockedRoom|fullGame|restart|defeat) run_scenario "$scenario" ;;
    *) echo "Неизвестный сценарий $scenario" >&2; exit 2 ;;
  esac
done
echo "Все сценарии прошли."
