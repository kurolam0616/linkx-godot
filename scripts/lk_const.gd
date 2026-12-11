class_name LK
extends RefCounted

## Shared metrics / palette for the LINKX board (design space is 1920x1080).

const CELL := 78.0
const BOARD := 9.0 * CELL                  # 702
const PANEL_PAD := 21.0
const PANEL := BOARD + PANEL_PAD * 2.0     # 744
const TRAY_W := 222.0
const TRAY_GAP := 36.0

# --- palette (mirrors the HTML build) ---
const C_BG_DEEP := Color("0b0f19")
const C_BG_INNER := Color("172038")
const C_PANEL := Color(0.078431, 0.105882, 0.176471, 0.78)   # rgba(20,27,45,.78)
const C_PANEL_SOLID := Color("131b2e")
const C_BORDER := Color(1, 1, 1, 0.10)
const C_BORDER_SOFT := Color(1, 1, 1, 0.06)
const C_BOARD_BG := Color("0f1626")

const C_P1 := Color("38bdf8")
const C_P1_GLOW := Color(0.219608, 0.741176, 0.972549, 0.55)
const C_P2 := Color("fbbf24")
const C_P2_GLOW := Color(0.984314, 0.749020, 0.141176, 0.55)

const C_TEXT := Color("f1f5f9")
const C_TEXT_DIM := Color("94a3b8")
const C_TEXT_SOFT := Color("cbd5e1")
const C_BAD := Color("f87171")

const C_P1_TOP := Color("7dd3fc")
const C_P1_BASE := Color("0ea5e9")
const C_P1_DARK := Color("0369a1")
const C_P2_TOP := Color("fde68a")
const C_P2_BASE := Color("f59e0b")
const C_P2_DARK := Color("b45309")

const C_BTN_CPU_A := Color("0284c7")
const C_BTN_CPU_B := Color("38bdf8")
const C_BTN_CPU_TXT := Color("081220")
const C_BTN_PVP_A := Color("d97706")
const C_BTN_PVP_B := Color("fbbf24")
const C_BTN_PVP_TXT := Color("1c1104")


static func player_main(who: int) -> Color:
	return C_P1 if who == 1 else C_P2


static func player_glow(who: int) -> Color:
	return C_P1_GLOW if who == 1 else C_P2_GLOW
