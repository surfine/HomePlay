#!/bin/zsh
# 本機、GitHub CI 與發版共用：編譯、兩組離線測試、桌寵 selftest。
# 用法：zsh tooling/ci.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
.build/release/session-tests
.build/release/iap2-offline-tests
# 無 GPU 時，桌寵 selftest 會略過 Metal 專屬檢查。
.build/release/homeplay-pet --selftest
touch .build/ci-last-pass
