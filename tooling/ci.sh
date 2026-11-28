#!/bin/zsh
# 本機跑跟 .github/workflows/ci.yml 一樣的檢查：編譯、三組離線測試、桌寵 selftest。
# 用法：zsh tooling/ci.sh
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
.build/release/session-tests
.build/release/iap2-offline-tests
.build/release/homeplay-pet --selftest
