#!/usr/bin/env python3
"""LINKX — 打包四個平台嘅交付物。

用法： python3 package.py
輸出： /workspace/03-deliverables/linkx-godot/
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent
BUILD = ROOT / "build"
OUT = Path("/workspace/03-deliverables/linkx-godot")
SHOTS = Path("/workspace/.ekko-tmp/shots_final")
VER = "1.0"

LINUX = BUILD / "linux" / "LINKX.x86_64"
WIN = BUILD / "windows" / "LINKX.exe"
ARM = BUILD / "linux-arm64" / "LINKX.aarch64"
APK = BUILD / "android" / "LINKX-release.apk"


def sha(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def zip_dir(src: Path, dest: Path, extra_root: Path = None) -> None:
    """zip src/ with unix perms preserved."""
    if dest.exists():
        dest.unlink()
    files = sorted(p for p in src.rglob("*") if p.is_file())
    with zipfile.ZipFile(dest, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for p in files:
            rel = p.relative_to(src).as_posix()
            zi = zipfile.ZipInfo.from_file(p, rel)
            mode = p.stat().st_mode & 0o777
            zi.external_attr = (0o100000 | mode) << 16
            zi.compress_type = zipfile.ZIP_DEFLATED
            with open(p, "rb") as fh:
                z.writestr(zi, fh.read())


def tar_gz(src: Path, dest: Path, arcname: str) -> None:
    if dest.exists():
        dest.unlink()
    subprocess.run(
        ["tar", "-czf", str(dest), "-C", str(src.parent), arcname],
        check=True,
    )


def make_icon(path: Path, size: int = 256) -> None:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=int(size * 0.2),
                        fill=(11, 15, 25, 255))
    q = size // 2
    pad = int(size * 0.11)
    cell = (q - pad * 2)
    cols = [((125, 211, 252), (14, 165, 233)), ((253, 230, 138), (245, 158, 11))]
    order = [(0, 0, 0), (1, 0, 1), (0, 1, 1), (1, 1, 0)]
    for gx, gy, ci in order:
        x0 = pad + gx * (cell + pad)
        y0 = pad + gy * (cell + pad)
        c0, c1 = cols[ci]
        tile = Image.new("RGBA", (cell, cell))
        td = ImageDraw.Draw(tile)
        for i in range(cell):
            t = i / max(cell - 1, 1)
            col = tuple(int(c0[k] + (c1[k] - c0[k]) * t) for k in range(3))
            td.line([(0, i), (cell, i)], fill=col + (255,))
        mask = Image.new("L", (cell, cell), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, cell - 1, cell - 1],
                                               radius=int(cell * 0.22), fill=255)
        img.paste(tile, (x0, y0), mask)
    img.save(path)


def check_fonts() -> int:
    """Fail the packaging step if any character used in the game is missing
    from the subset font (that shows up as tofu boxes on the device)."""
    from fontTools.ttLib import TTFont

    chars = set()
    for f in list(ROOT.rglob("*.gd")) + list(ROOT.rglob("*.tscn")):
        chars |= set(f.read_text(encoding="utf-8"))
    chars = {c for c in chars if ord(c) >= 32}
    bad = 0
    for name in ("Regular", "Bold"):
        cmap = set(TTFont(ROOT / "fonts" / f"Linkx-{name}.ttf").getBestCmap().keys())
        missing = sorted(c for c in chars if ord(c) not in cmap)
        if missing:
            bad += len(missing)
            print(f"  !! {name} 缺少字形: {''.join(missing)}", file=sys.stderr)
    print(f"font coverage: {len(chars)} chars used, missing {bad}")
    return bad


def main() -> int:
    if check_fonts():
        print("字型缺字 — 先跑 tools_mkfont.py 重做子集", file=sys.stderr)
        return 1
    for p in (LINUX, WIN, ARM, APK):
        if not p.exists():
            print(f"缺少 {p} — 先跑 ./build.sh", file=sys.stderr)
            return 1

    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    (OUT / "shots").mkdir()

    for png in sorted(SHOTS.glob("*.png")):
        shutil.copy2(png, OUT / "shots" / png.name)

    icon = OUT / "shots" / "icon.png"
    make_icon(icon)

    readme_common = """LINKX — 9x9 多連方塊重力對決（Godot 4.7 重製版）
================================================

規則同原版 HTML/PICO-8 版完全一樣：
  • 重力支撐：方塊落下時，底部每一格都必須有實體支撐（不可懸空）
  • 連線獲勝：八方向（含斜角）連通棋盤兩條相對邊界即勝
  • 僵局計分：雙方都無處可落子時，最大連通區塊格數多者勝

操作
  欄位      ← →        滑鼠移動      十字鍵 ← → ／左類比
  選方塊    ↑ ↓        點側欄        十字鍵 ↑ ↓ ／左類比
  旋轉鏡像  Z / K       右鍵 / 滾輪   B / X / RB（順時針）  LB（逆時針）
  落下      X / Space   左鍵          A（或 Y）
  選單/暫停 Esc                        Start
  返回      —                          Back / Select
  退出遊戲  右上「退出」／主選單「退出遊戲」／暫停選單 → 退出遊戲
            手柄強制退出：長按 Start + Select 0.6 秒（任何畫面）
  觸控：下方六個按鈕（Android）

"""

    # ---------------- Linux
    pkg = OUT / "linkx-pc-linux"
    pkg.mkdir()
    shutil.copy2(LINUX, pkg / "LINKX.x86_64")
    os.chmod(pkg / "LINKX.x86_64", 0o755)
    (pkg / "README.txt").write_text(readme_common + """Linux x86_64
------------
  chmod +x LINKX.x86_64
  ./LINKX.x86_64

單一檔案，遊戲資料已經內嵌（唔需要 .pck）。
需要 OpenGL 3.3+（用 gl_compatibility 渲染器，Mesa/Intel/AMD/NVIDIA 都行）。
""", encoding="utf-8")
    tar_gz(pkg, OUT / "linkx-godot-pc-linux-x86_64.tar.gz", "linkx-pc-linux")

    # ---------------- Windows
    pkg = OUT / "linkx-pc-windows"
    pkg.mkdir()
    shutil.copy2(WIN, pkg / "LINKX.exe")
    (pkg / "README.txt").write_text(readme_common + """Windows x64
-----------
  雙擊 LINKX.exe

單一檔案，遊戲資料已經內嵌（唔需要 .pck 或 dll）。
需要 OpenGL 3.3+ 顯示卡驅動（Windows 10/11 內建驅動一般夠用）。
""", encoding="utf-8")
    zip_dir(pkg, OUT / "linkx-godot-pc-windows-x64.zip")

    # ---------------- Android
    pkg = OUT / "linkx-android"
    pkg.mkdir()
    apk_out = pkg / f"LINKX-v{VER}-android-arm64.apk"
    shutil.copy2(APK, apk_out)
    (pkg / "README.txt").write_text(readme_common + """Android（arm64-v8a，Android 7.0 / API 24 以上）
----------------------------------------------
  adb install LINKX-v1.0-android-arm64.apk
  （或者直接喺手機開檔案安裝；同其他 APK 一樣要允許「未知來源」）

• 橫向鎖定（sensorLandscape），全螢幕
• 簽名：自簽 release keystore（project 內 build/keys/linkx-release.keystore）
• 觸控：點棋盤揀欄位、再點同一欄就落子；下面有六個大按鈕
""", encoding="utf-8")

    # ---------------- RG Vita Pro / PortMaster
    pkg = OUT / "linkx-rgvitapro"
    pkg.mkdir()
    shutil.copy2(ROOT / "ports" / "linkx-rgvitapro" / "Linkx.sh", pkg / "Linkx.sh")
    os.chmod(pkg / "Linkx.sh", 0o755)
    game = pkg / "Linkx"
    game.mkdir()
    shutil.copy2(ARM, game / "linkx")
    os.chmod(game / "linkx", 0o755)
    shutil.copy2(icon, game / "icon.png")
    shutil.copy2(ROOT / "ports" / "linkx-rgvitapro" / "buttons.cfg.example",
                 game / "buttons.cfg.example")
    if (SHOTS / "02_play.png").exists():
        shutil.copy2(SHOTS / "02_play.png", game / "screenshot.png")
    (game / "README.txt").write_text(readme_common + """RG Vita Pro / ROCKNIX aarch64（PortMaster 版）
--------------------------------------------
安裝：
  1. 把 linkx-godot-rgvitapro-port-v1.0.zip 解到 /roms/ports/
     （解完應該見到 /roms/ports/Linkx.sh 同 /roms/ports/Linkx/）
  2. 前端（EmulationStation）重開就會多一個 Linkx 入口
  3. 第一次啟動會建立 Linkx/conf/（存設定）同 Linkx/log.txt

內容：
  linkx        Godot 4.7 aarch64 原生執行檔（PCK 已內嵌）
  Linkx.sh     PortMaster 啟動器（依次試 wayland → x11 → 自動）

手掣：Godot 直接讀 /dev/input，唔需要 SDL 對應。
      十字鍵／左類比：移動欄位、選方塊
      A（或 Y）：落下、選單確認；B／X／RB：旋轉；Start：選單／暫停；Back：返回
      Start → 暫停選單有「繼續遊戲 / 返回主選單 / 退出遊戲」

手柄有問題時點查：
  1. 睇 log.txt 頭幾行，會印 [pad] connected: [...] 同每個手掣嘅名／GUID。
     如果係 [pad] connected: []，即係 OS 層面冇手掣俾 Godot 睇到（權限／驅動問題）。
  2. 需要更詳細嘅按鍵紀錄：喺 conf/ 放一個叫 pad_debug 嘅空檔案，會 print 每次按鍵。
  3. 按鍵對應唔對：cp buttons.cfg.example conf/buttons.cfg 再改（唔需要重裝）。

如果方塊睇落發白／透光（部分 Mali/Panfrost 驅動嘅 alpha blending）：
  建立空檔案 Linkx/conf/no_glow 就會關掉外發光（或者自己 export LINKX_NO_GLOW=1）。
如果黑畫面：睇 Linkx/log.txt，多數係 display driver；可以自己試
  ./linkx --display-driver x11 --verbose
""", encoding="utf-8")
    (pkg / "port.json").write_text(json.dumps({
        "version": 3,
        "name": "linkx.zip",
        "items": ["Linkx.sh", "Linkx/"],
        "items_opt": [],
        "attr": {
            "title": "LINKX",
            "desc": "9x9 polyomino tactical duel — Godot remake",
            "inst": "Unzip to /roms/ports/",
        },
    }, ensure_ascii=False, indent=2), encoding="utf-8")
    zip_dir(pkg, OUT / f"linkx-godot-rgvitapro-port-v{VER}.zip")

    # ---------------- top level README
    (OUT / "README.md").write_text(f"""# LINKX — Godot 重製版 v{VER}

由 `LinkX強化版.html`（canvas 版）重寫成 Godot 4.7 專案，**規則、畫面美術、AI 思考全部保留**，另外加手柄同觸控。

## 交付物

| 檔案 | 平台 | 大小 |
|---|---|---|
| `linkx-godot-pc-linux-x86_64.tar.gz` | Linux x86_64 | { (OUT / 'linkx-godot-pc-linux-x86_64.tar.gz').stat().st_size / 1e6:.1f} MB |
| `linkx-godot-pc-windows-x64.zip` | Windows x64 | { (OUT / 'linkx-godot-pc-windows-x64.zip').stat().st_size / 1e6:.1f} MB |
| `LINKX-v{VER}-android-arm64.apk` | Android arm64（API 24+） | { apk_out.stat().st_size / 1e6:.1f} MB |
| `linkx-godot-rgvitapro-port-v{VER}.zip` | RG Vita Pro / ROCKNIX aarch64（PortMaster） | { (OUT / f'linkx-godot-rgvitapro-port-v{VER}.zip').stat().st_size / 1e6:.1f} MB |

（APK 喺 `linkx-android/` 入面；截圖喺 `shots/`。）

## 操作

| 動作 | 鍵盤 | 滑鼠 | 手柄 | 觸控 |
|---|---|---|---|---|
| 移動欄位 | ← → | 移動 | 十字鍵 ← → / 左類比 | ← → 按鈕／點棋盤 |
| 換方塊 | ↑ ↓ | 點側欄 | 十字鍵 ↑ ↓ / 左類比 | ↑ ↓ 按鈕 |
| 旋轉／鏡像 | Z | 右鍵・滾輪 | B / X / RB | 「旋轉」 |
| 落下 | X / Space / Enter | 左鍵 | A | 「落下」 |
| 選單／暫停 | Esc | 「選單」 | Start | 「選單」 |

## 有驗證過嘅嘢

* **規則 parity**：120 張隨機局面 × 每步全部 座位/方位/欄位 fit 值，同原版 JS 引擎**逐位一致**（`ref-js/parity`，60 局 × 34 步、782 個合法落子）。
* **AI**：同一套 2-ply 搜索（立即勝 → 阻擋 → 反手搜索 + 連通威脅距離），對隨機對手 60 局 **60 勝 0 負**，中局思考時間 ~45 ms。
* **手柄整合**：真 `main.tscn` + 模擬 joypad 事件，29 項檢查全過（十字鍵、左類比、A/B/Start、鍵盤、2P 模式）。
* **平台包**：4 個平台都成功匯出；Linux 版實機（x86_64 + Mesa）跑過並截圖。

## 已知限制

* **RGVita port 未上真機**：本機無 aarch64 掌機，只驗證到 binary 架構（ELF aarch64）、啟動器語法、glibc 需求；第一次上機請睇 `Linkx/log.txt`。
* **Android 未跑模擬器**：冇 KVM 開唔到 emulator，只驗證 APK 結構、簽名、arm64-v8a、橫向鎖定。
* 音效係即時合成嘅 WAV（同原版 WebAudio 一樣冇音檔），Android/掌機上如果有 audio driver 問題會靜音但唔會 crash。

## 專案位置

`/workspace/02-projects/linkx/godot` — `./build.sh` 出四個平台，`./test.sh` 跑測試。
""", encoding="utf-8")

    print()
    for p in sorted(OUT.rglob("*")):
        if p.is_file():
            print(f"{p.relative_to(OUT)!s:55s} {p.stat().st_size:>12,}  {sha(p)[:16] if p.suffix in ('.gz', '.zip', '.apk') else ''}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
