#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate
xcodebuild -scheme GameCatTouchTests -destination "platform=iOS Simulator,name=${1:-iPhone 16 Pro}" \
  -derivedDataPath .dd-touch -parallel-testing-enabled NO \
  GAMECAT_APP_ID=com.brikalov.gamecat.scenarios ASSETCATALOG_COMPILER_APPICON_NAME=QAIcon test
