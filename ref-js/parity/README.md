# 參考引擎（對照用）

`ref.js` 係由原版 `LinkX強化版.html` 抽出嚟嘅純規則／AI 部分（`const NCOL = 9;`
到 `aiPick()` 為止），加咗一段 dump harness；畫面／DOM 部分冇抽出。

* `scenarios.json` — 60 局 × 34 步固定隨機種子嘅棋步序列
* `compare.py` — 比對兩邊 dump（`null` 對 `-1` 會正規化）
* 跑法：見 `../godot/test.sh`

用途：保證 Godot 版嘅 fit/place/連通/僵局/AI 判斷同原版**逐位一致**。
