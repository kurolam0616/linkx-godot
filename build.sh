#!/usr/bin/env bash
# LINKX — 一鍵匯出四個平台（Linux x86_64 / Windows x64 / Linux arm64 / Android arm64）
# 用法： ./build.sh          全部
#        ./build.sh linux    只出某個（linux|windows|arm64|android）
set -euo pipefail
GODOT=${GODOT:-/opt/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")"
mkdir -p build/linux build/windows build/linux-arm64 build/android build/keys

echo "== import =="
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

what=${1:-all}
if [ "$what" = "all" ] || [ "$what" = "linux" ]; then
  echo "== Linux x86_64 =="
  "$GODOT" --headless --path . --export-release "Linux" build/linux/LINKX.x86_64 2>&1 | tail -2
fi
if [ "$what" = "all" ] || [ "$what" = "windows" ]; then
  echo "== Windows x64 =="
  "$GODOT" --headless --path . --export-release "Windows" build/windows/LINKX.exe 2>&1 | tail -2
fi
if [ "$what" = "all" ] || [ "$what" = "arm64" ]; then
  echo "== Linux arm64 (ROCKNIX / RG Vita Pro) =="
  "$GODOT" --headless --path . --export-release "LinuxARM64" build/linux-arm64/LINKX.aarch64 2>&1 | tail -2
fi
if [ "$what" = "all" ] || [ "$what" = "android" ]; then
  echo "== Android arm64 (signed release) =="
  "$GODOT" --headless --path . --export-release "Android" build/android/LINKX-release.apk 2>&1 | tail -2
fi

echo
ls -la build/linux build/windows build/linux-arm64 build/android 2>/dev/null | grep -E 'LINKX|:' || true
