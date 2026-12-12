#!/bin/bash
# PORTMASTER: linkx.zip, Linkx.sh
#
# LINKX — 9x9 多連方塊重力對決（Godot 4.7 原生 aarch64 執行檔）
# 目標機：ROCKNIX / ArkOS 等 aarch64 掌機（RG Vita Pro / RK3576 等）
#
# 安裝：把 linkx.zip 解到 /roms/ports/（或用 PortMaster 安裝），
#       前端就會多一個 "Linkx"（LINKX）入口。
# 記錄：同一個資料夾嘅 log.txt 會有完整啟動紀錄。

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

controlfolder=""
for d in "/opt/system/Tools/PortMaster" "/opt/tools/PortMaster" \
         "$XDG_DATA_HOME/PortMaster" "/roms/ports/PortMaster" \
         "/storage/roms/ports/PortMaster"; do
  if [ -d "$d" ]; then controlfolder="$d"; break; fi
done

if [ -n "$controlfolder" ] && [ -f "$controlfolder/control.txt" ]; then
  source "$controlfolder/control.txt"
fi
if [ -n "$controlfolder" ] && [ -n "${CFW_NAME:-}" ] && [ -f "$controlfolder/mod_${CFW_NAME}.txt" ]; then
  source "$controlfolder/mod_${CFW_NAME}.txt"
fi
command -v get_controls >/dev/null 2>&1 && get_controls

GAMEDIR="/${directory:-roms}/ports/Linkx"
[ -d "$GAMEDIR" ] || GAMEDIR="/storage/roms/ports/Linkx"
[ -d "$GAMEDIR" ] || GAMEDIR="$(cd "$(dirname "$0")" && pwd)/Linkx"
CONFDIR="$GAMEDIR/conf"
mkdir -p "$CONFDIR"

cd "$GAMEDIR" || exit 1
exec > >(tee "$GAMEDIR/log.txt") 2>&1

echo "=== $(date) LINKX ==="
echo "CFW=${CFW_NAME:-unknown} ${CFW_VERSION:-}  ARCH=$(uname -m)  RES=${DISPLAY_WIDTH:-?}x${DISPLAY_HEIGHT:-?}"
echo "GAMEDIR=$GAMEDIR"

chmod +x ./linkx 2>/dev/null

export HOME="$GAMEDIR"
export XDG_DATA_HOME="$CONFDIR"
export XDG_CONFIG_HOME="$CONFDIR"
export XDG_CACHE_HOME="$CONFDIR/cache"
mkdir -p "$XDG_CACHE_HOME"

# 手掣唔經 SDL：Godot 直讀 /dev/input/js*、/dev/input/event*
unset SDL_VIDEODRIVER
unset SDL_AUDIODRIVER

# 簡單繪圖模式：如果方塊睇落發白／透光（部分 Mali/Panfrost 驅動嘅 blending），
# 喺 conf/ 放一個叫 no_glow 嘅空檔案就會關掉外發光，或者自己 export LINKX_NO_GLOW=1
[ -f "$CONFDIR/no_glow" ] && export LINKX_NO_GLOW=1
echo "LINKX_NO_GLOW=${LINKX_NO_GLOW:-0}"

# 手柄除錯：conf/pad_debug 存在就會逐個按鍵 print 落 log.txt
[ -f "$CONFDIR/pad_debug" ] && export LINKX_PAD_DEBUG=1
echo "LINKX_PAD_DEBUG=${LINKX_PAD_DEBUG:-0}"

RES="${DISPLAY_WIDTH:-1920}x${DISPLAY_HEIGHT:-1080}"

# 依次試 wayland → x11 → 由 Godot 自己揀
RC=1
for drv in wayland x11 auto; do
  if [ "$drv" = "auto" ]; then
    echo "--- try: auto ---"
    ./linkx --resolution "$RES" --fullscreen
  else
    echo "--- try: $drv ---"
    ./linkx --display-driver "$drv" --resolution "$RES" --fullscreen
  fi
  RC=$?
  echo "driver=$drv exit=$RC"
  [ $RC -eq 0 ] && break
  sleep 1
done

command -v pm_finish >/dev/null 2>&1 && pm_finish
exit $RC
