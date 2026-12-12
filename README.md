# LINKX — Godot 重製版（原始碼）

原版：`LinkX強化版.html`（canvas 版，規則參考 PICO-8 版本）。
呢個版本用 Godot 4.7 重寫，保留原本嘅畫面美術、規則同 AI 思考，加手柄／觸控，
出四個平台：Linux x86_64、Windows x64、Android arm64、Linux arm64（RG Vita Pro / ROCKNIX）。

## 目錄

```
project.godot            1920×1080 設計空間、canvas_items + expand、gl_compatibility
scenes/main.tscn         只有一個 Control，UI 全部由程式砌
scripts/
  lk_const.gd            尺寸／色票（同 HTML 的 CSS 變數一對一）
  linkx_engine.gd        規則引擎：7 種多連方塊、旋轉+鏡像去重、重力支撐、八向連通、僵局
  linkx_ai.gd            2-ply AI：立即勝 → 阻擋 → 反手搜索 + 連通威脅距離（0-1 BFS）
  art.gd                 程序化美術：SDF 圓角 + 對角漸層方塊、光暈、字型
  board_view.gd          棋盤繪製：格線、方塊、虛影、掉落／粒子／震動、勝利連線
  tray_item.gd           側欄方塊列
  grad_button.gd         漸層按鈕（shader 圓角 + Label 圖層）
  pill.gd / glabel.gd    回合膠囊、漸層文字
  sound.gd               即時合成音效（16-bit WAV，同原版 WebAudio 一致嘅音高／包絡）
  main.gd                流程、輸入（鍵鼠／手柄／觸控）、動畫、選單、截圖工具
shaders/round_grad.gdshader
fonts/Linkx-*.ttf        Noto Sans CJK TC 子集（只留遊戲用到嘅字，每個 ~136 KB）
tests/
  test_engine.gd         規則 + AI 測試（59 項）
  test_input.gd          手柄／鍵盤整合測試（29 項，用真 main.tscn）
  parity_dump.gd         同參考 JS 引擎對照用嘅 dump
  dump_art.gd            美術素材 dump（除錯用）
../ref-js/parity/        由原版 HTML 抽出嘅 JS 引擎 + 對照腳本
build.sh                 一鍵出四個平台
test.sh                  跑全部測試
package.py               打包交付物到 /workspace/03-deliverables/linkx-godot/
```

## 規則重點（同原版一致）

* 落子位置由單一方程式決定：`h[c] + bottom(c) == K`（所有碰到嘅欄都要相等），`r = 8 - K`。
  所以「L 形」呢類底面唔平嘅方塊，只可以放喺高度一致嘅欄位上面。
* 連通用八方向 flood fill；贏 = 同一個 group 同時掂到左＋右（或上＋下）兩條邊。
* 雙方都無合法落子 → 比最大連通區塊格數。

## 手柄

`main.gd :: _setup_actions()` 用程式註冊 InputMap，唔靠 project.godot：

| 動作 | 綁定 |
|---|---|
| lk_left/right/up/down | ←→↑↓、A/D/W/S、十字鍵、左類比 X/Y |
| lk_rotate（順時針） | Z、K、B、X、RB |
| lk_rotate_ccw（逆時針） | L、LB |
| lk_drop（＝選單確認） | X / Space / Enter / J、A、Y |
| lk_menu（＝選單返回） | Esc、Start |
| lk_cancel | Backspace、Back（Select） |

所有 joypad 事件都用 `device = -1` 綁定 —— 手掣 enumerate 成 #0 / #1 甚至同時有兩個
裝置都會照觸發（實機上 RG Vita Pro 就係 #1，舊版綁死 0 所以成個 UI 冇反應）。

強制退出：任何畫面長按 **Start + Select**（或 Esc+Backspace）0.6 秒。

`conf/buttons.cfg`（或執行檔旁 強制退出：任何畫面長按 **Start + Select**（或 Esc+Backspace）0.6 秒。

`conf/buttons.cfg`）可以逐個鍵覆蓋，
`LINKX_PAD_DEBUG=1` 會逐個按鍵 print 去 log：方便唔改 build 就修好按鈕對應。

方向用自家 repeat（0.32s 延遲 → 0.10s 連發），類比同數位共用同一條路徑。

退出：標題／遊戲畫面右上「退出」，或者暫停選單（Esc / Start）→「退出遊戲」。

繪圖：方塊外發光分兩趟畫（先全部 glow，再全部面），否則每個方塊嘅 glow 會蓋到鄰居個面，
密堆時睇落會似「半透明」。方塊貼圖係 POT（128 / 256），boot 時一次 bake 好，
每塊面下面仲有一層實色圓角 rect 做保險。部分 Mali/Panfrost 驅動如果仍然怪，
可以 `LINKX_NO_GLOW=1`（掌機版放 `Linkx/conf/no_glow`）關掉外發光。

## 建置

```bash
./build.sh            # 四個平台
./build.sh android    # 只出 APK
./test.sh             # 測試
python3 package.py    # 打包
```

Godot：`/opt/godot/Godot_v4.7-stable_linux.x86_64`
Android：SDK `/opt/android-sdk`、JDK 17（editor settings 已設好）
簽名：`build/keys/linkx-release.keystore`（alias `linkx` / 密碼 `linkx1234`）
