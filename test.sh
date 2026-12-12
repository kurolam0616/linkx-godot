#!/usr/bin/env bash
# LINKX — 測試套件
#   rules/AI   : 規則、重力、連通、僵局、AI 戰術與強度
#   input      : 手柄／鍵盤整合測試（真 main.tscn）
#   parity     : 同參考 JS 引擎逐位對齊（需要 node）
set -euo pipefail
GODOT=${GODOT:-/opt/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")"

echo "=== rules + AI ==="
"$GODOT" --headless --path . --script tests/test_engine.gd 2>&1 | grep -v '^Godot Engine'

echo "=== gamepad UI walk-through (all screens) ==="
"$GODOT" --headless --path . --script tests/test_pad_ui.gd 2>&1 | grep -v '^Godot Engine'

echo "=== input (gamepad / keyboard) ==="
"$GODOT" --headless --path . --script tests/test_input.gd 2>&1 | grep -v '^Godot Engine'

if command -v node >/dev/null 2>&1 && [ -f ref-js/parity/ref.js ]; then
  echo "=== parity vs reference JS engine ==="
  node ref-js/parity/ref.js ref-js/parity/scenarios.json /tmp/lk_ref.json >/dev/null
  "$GODOT" --headless --path . --script tests/parity_dump.gd -- \
      ref-js/parity/scenarios.json /tmp/lk_gd.json 2>&1 | grep -v '^Godot Engine'
  python3 ref-js/parity/compare.py /tmp/lk_ref.json /tmp/lk_gd.json
fi
