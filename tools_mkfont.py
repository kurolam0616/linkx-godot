import sys
from pathlib import Path

root = Path('/workspace/02-projects/linkx/godot')
chars = set()
for p in list(root.rglob('*.gd')) + list(root.rglob('*.tscn')):
    chars |= set(p.read_text(encoding='utf-8'))

# 安全網：ASCII + 常用全角標點 + 箭頭/符號 + 遊戲會用到的字（避免日後加字變豆腐）
safety = (
    '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
    ' !"#$%&\'()*+,-./:;<=>?@[\\]^_`{|}~'
    '×÷±•·…°±←→↑↓↔↕▲▼◀▶★☆✓♪♦●○■□'
    '，。！？、；：「」『』（）《》〈〉【】—－～／＼｜＋＝％＆＃＠＊'
    '開始退出遊戲設定說明按鈕確認取消選單繼續返回暫停重新載入存檔讀取'
    '音效音量靜音難度簡單普通困難勝利失敗平手和局回合玩家電腦先手後手'
    '方塊棋盤格子邊界連通最大支撐重力旋轉鏡像落下移動欄位測試偵測手掣'
    '按鍵方向鍵盤滑鼠觸控螢幕全視窗視窗尺寸落子放置阻擋思考等待中'
    '藍方金方紅色綠色黃色白色黑色分數得分時間分秒局數勝負場'
    '第一第二單人雙人對戰模式同機本機設定檔記錄錯誤警告提示資訊'
    '版本更新安裝解除說明文件操作幫助教學玩法規則目標計分僵局'
    '左邊右邊上下中間中心角落水平垂直斜角對角相鄰連接路徑'
    '準備完成結束通過達到超過不足剩餘總共平均最高最低'
    '你可以我他她們我們大家玩家們'
    '無法顯示冇仍然使用需要開啟關閉檢查正常異常'
)
chars |= set(safety)
chars = {c for c in chars if ord(c) >= 32}
txt = ''.join(sorted(chars))
Path('/workspace/.ekko-tmp/fontchars.txt').write_text(txt, encoding='utf-8')
print('chars:', len(txt))

from fontTools.ttLib import TTCollection
from fontTools import subset

for name in ['Regular', 'Bold']:
    src = f'/usr/share/fonts/opentype/noto/NotoSansCJK-{name}.ttc'
    coll = TTCollection(src)
    idx = next(i for i, f in enumerate(coll.fonts)
               if f['name'].getDebugName(1) == 'Noto Sans CJK TC')
    font = coll.fonts[idx]
    opts = subset.Options()
    opts.layout_features = ['*']
    opts.name_IDs = ['*']
    opts.notdef_outline = True
    opts.recalc_bounds = True
    ss = subset.Subsetter(options=opts)
    ss.populate(text=txt)
    ss.subset(font)
    out = root / 'fonts' / f'Linkx-{name}.ttf'
    font.flavor = None
    font.save(str(out))
    print('wrote', out.name, out.stat().st_size)

# verify coverage
from fontTools.ttLib import TTFont
bad = 0
for name in ['Regular', 'Bold']:
    cmap = set(TTFont(root / 'fonts' / f'Linkx-{name}.ttf').getBestCmap().keys())
    missing = [c for c in chars if ord(c) not in cmap]
    print(name, 'missing:', ''.join(missing) or '(none)')
    bad += len(missing)
sys.exit(1 if bad else 0)
