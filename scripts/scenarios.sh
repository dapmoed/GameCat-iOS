#!/bin/bash
# bash scripts/scenarios.sh [устройство] [имена сценариев в нужном порядке]
source "$(dirname "$0")/scenario-common.sh"
prepare_scenarios
if (( $# )); then shift; fi
if (( ! $# )); then
  set -- lockedRoom unlock menu pause profile fullGame restart defeat combat
fi
for scenario in "$@"; do
  case "$scenario" in
    benchmark) for _ in {1..10}; do run_scenario startup; done; run_scenario benchmark ;;
    chapters) run_scenario bothChapters; run_scenario resumeAnnex ;;
    restore) run_scenario saveFight; run_scenario resumeFight; run_scenario fullGame; run_scenario resumeVictory ;;
    unlock) run_scenario unlockKitchen; run_scenario resumePantry ;;
    menu|pause|profile|lockedRoom|fullGame|restart|defeat|combat|layout|hint|search|replay|resources|accessibility) run_scenario "$scenario" ;;
    *) echo "Неизвестный сценарий $scenario" >&2; exit 2 ;;
  esac
done
echo "Все сценарии прошли."
