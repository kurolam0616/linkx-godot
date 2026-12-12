extends Control

## LINKX — 9x9 polyomino tactical duel. Godot remake of the canvas build:
## same art direction, same gravity/connection rules and the same 2-ply AI,
## plus gamepad + touch input.

enum Mode { TITLE, PLAY, OVER, PAUSE }

const DIR_DELAY := 0.32
const DIR_REPEAT := 0.10
const STAGE_SIZE := Vector2(1920, 1080)

var engine := LinkxEngine.new()
var ai: LinkxAI
var snd: Sfx

var mode: int = Mode.TITLE
var two_p := false
var first_turn := 0
var selw := [0, 0]
var oiw := [0, 0]
var sel_col := 4
var run_id := 0
var muted := false
var busy := false

var stage: Control
var board: BoardView
var tray_items: Array = [[], []]
var tray_panels: Array = []
var tray_titles: Array = []
var pill: LkPill
var toast: Label
var toast_t := 0.0
var sound_btn: GradButton
var pad_status: Label
var _pad_tick := 0.0
var _exit_hold := 0.0

var title_ov: Control
var over_ov: Control
var pause_ov: Control
var over_title: Label
var over_reason: Label
var stat_p1: Label
var stat_p2: Label
var stat_p2_lbl: Label
var starter_btns: Array = []
var title_buttons: Array = []
var over_buttons: Array = []
var pause_buttons: Array = []

var menu: Array = []
var menu_i := 0

var touch_bar: Control
var hints_bar: Control
var dir_state := [{"dir": 0, "t": 0.0}, {"dir": 0, "t": 0.0}]


func _ready() -> void:
	_setup_actions()
	Art.prebake()
	ai = LinkxAI.new(engine)
	snd = Sfx.new()
	add_child(snd)
	_build_bg()
	_build_stage()
	_build_title_overlay()
	_build_over_overlay()
	_build_pause_overlay()
	_build_touch_bar()
	if DisplayServer.is_touchscreen_available() or OS.has_feature("android"):
		touch_bar.visible = true
		hints_bar.visible = false
	_show_title()
	_set_first(first_turn, true)
	_update_pad_status()
	_capture_if_requested()


# ============================================================== scaffolding
func _mk_sb(col: Color, radius: float, border: Color, bw: float,
		shadow: Color = Color(0, 0, 0, 0), shadow_size: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.set_border_width_all(int(int(bw)))
	sb.border_color = border
	sb.shadow_color = shadow
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2(0, minf(shadow_size, 22))
	return sb


func _soft_sb(radius: float = 18.0) -> StyleBoxFlat:
	return _mk_sb(Color(0, 0, 0, 0.28), radius, Color(1, 1, 1, 0.06), 1.0)


func _board_sb() -> StyleBoxFlat:
	var sb := _mk_sb(LK.C_PANEL, 30.0, LK.C_BORDER, 1.5, Color(0, 0, 0, 0.55), 26)
	sb.content_margin_left = LK.PANEL_PAD
	sb.content_margin_top = LK.PANEL_PAD
	sb.content_margin_right = LK.PANEL_PAD
	sb.content_margin_bottom = LK.PANEL_PAD
	return sb


func _card_sb() -> StyleBoxFlat:
	return _mk_sb(LK.C_PANEL_SOLID, 33.0, Color(1, 1, 1, 0.14), 1.5,
			Color(0, 0, 0, 0.7), 44)


func _mk_label(text: String, fs: int, col: Color, use_bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Art.bold() if use_bold else Art.regular())
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _build_bg() -> void:
	var grad := Gradient.new()
	grad.set_color(0, LK.C_BG_INNER)
	grad.set_color(1, LK.C_BG_DEEP)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.16)
	tex.fill_to = Vector2(0.5, 0.95)
	tex.width = 512
	tex.height = 512
	var tr := TextureRect.new()
	tr.texture = tex
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)


func _build_stage() -> void:
	stage = Control.new()
	stage.anchor_left = 0.5
	stage.anchor_top = 0.5
	stage.anchor_right = 0.5
	stage.anchor_bottom = 0.5
	stage.offset_left = -STAGE_SIZE.x * 0.5
	stage.offset_top = -STAGE_SIZE.y * 0.5
	stage.offset_right = STAGE_SIZE.x * 0.5
	stage.offset_bottom = STAGE_SIZE.y * 0.5
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)

	# ---- header
	var header := Control.new()
	header.position = Vector2(0, 16)
	header.size = Vector2(1920, 96)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(header)

	var logo := GLabel.new()
	logo.text = "LINKX"
	logo.font_size = 58
	logo.spacing = 20.0
	logo.position = Vector2(58, 8)
	logo.size = Vector2(420, 82)
	header.add_child(logo)

	var hb := HBoxContainer.new()
	hb.anchor_left = 1.0
	hb.anchor_right = 1.0
	hb.offset_left = -800.0
	hb.offset_right = -58.0
	hb.offset_top = 12.0
	hb.offset_bottom = 84.0
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 18)
	header.add_child(hb)

	var rot := GradButton.new("旋轉 (Z)", GradButton.KIND_ICON, 26)
	rot.custom_minimum_size = Vector2(196, 68)
	rot.radius = 12.0
	rot.pressed.connect(_rotate)
	hb.add_child(rot)

	sound_btn = GradButton.new("音效 開", GradButton.KIND_ICON, 26)
	sound_btn.custom_minimum_size = Vector2(176, 68)
	sound_btn.radius = 12.0
	sound_btn.pressed.connect(_toggle_sound)
	hb.add_child(sound_btn)

	var menu_btn := GradButton.new("選單", GradButton.KIND_ICON, 26)
	menu_btn.custom_minimum_size = Vector2(148, 68)
	menu_btn.radius = 12.0
	menu_btn.pressed.connect(_open_pause)
	hb.add_child(menu_btn)

	var quit_btn := GradButton.new("退出", GradButton.KIND_ICON, 26)
	quit_btn.custom_minimum_size = Vector2(124, 68)
	quit_btn.radius = 12.0
	quit_btn.pressed.connect(_quit)
	hb.add_child(quit_btn)

	# ---- status banner
	var banner := HBoxContainer.new()
	banner.position = Vector2(0, 118)
	banner.size = Vector2(1920, 66)
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_theme_constant_override("separation", 26)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(banner)

	pill = LkPill.new()
	banner.add_child(pill)

	toast = _mk_label("", 26, LK.C_BAD, true)
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(toast)

	# ---- arena
	var arena := HBoxContainer.new()
	arena.position = Vector2(330, 196)
	arena.size = Vector2(1260, 744)
	arena.alignment = BoxContainer.ALIGNMENT_CENTER
	arena.add_theme_constant_override("separation", int(LK.TRAY_GAP))
	stage.add_child(arena)

	tray_panels.append(_build_tray(1))
	arena.add_child(tray_panels[0])

	var board_panel := PanelContainer.new()
	board_panel.custom_minimum_size = Vector2(LK.PANEL, LK.PANEL)
	board_panel.add_theme_stylebox_override("panel", _board_sb())
	board = BoardView.new()
	board.column_changed.connect(_on_column_changed)
	board.drop_requested.connect(_try_drop)
	board.rotate_requested.connect(_rotate)
	board_panel.add_child(board)
	arena.add_child(board_panel)

	tray_panels.append(_build_tray(2))
	arena.add_child(tray_panels[1])

	# ---- hints
	var hints := HBoxContainer.new()
	hints_bar = hints
	hints.position = Vector2(0, 962)
	hints.size = Vector2(1920, 60)
	hints.alignment = BoxContainer.ALIGNMENT_CENTER
	hints.add_theme_constant_override("separation", 30)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hints)
	for t in [
		"← → ／滑鼠：選欄位",
		"↑ ↓ ／側欄：選方塊",
		"Z／K · 右鍵 · 滾輪：旋轉",
		"X／Space／左鍵：落下",
		"手柄：十字鍵移動 · A 落下 · X／B 旋轉 · LB／RB 左右旋轉 · Start 選單",
	]:
		hints.add_child(_mk_label(t, 21, LK.C_TEXT_DIM))

	var ver := _mk_label("LINKX v1.0 · Godot", 18, Color(1, 1, 1, 0.20))
	ver.position = Vector2(58, 1036)
	ver.size = Vector2(400, 30)
	stage.add_child(ver)


func _build_tray(player: int) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(LK.TRAY_W, LK.PANEL)
	pc.add_theme_stylebox_override("panel",
			_mk_sb(LK.C_PANEL, 25.0, LK.C_BORDER, 1.5))
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 22)
	mc.add_theme_constant_override("margin_right", 22)
	mc.add_theme_constant_override("margin_top", 20)
	mc.add_theme_constant_override("margin_bottom", 22)
	pc.add_child(mc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 9)
	mc.add_child(vb)

	var title := _mk_label("BLUE (P1)" if player == 1 else "CPU (P2)", 26,
			LK.player_main(player), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(0, 46)
	vb.add_child(title)
	tray_titles.append(title)

	for s in range(7):
		var it := TrayItem.new()
		it.player = player
		it.shape_idx = s
		it.custom_minimum_size = Vector2(0, 82)
		it.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		it.picked.connect(_on_tray_pick)
		vb.add_child(it)
		tray_items[player - 1].append(it)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spacer)
	return pc


# ------------------------------------------------------------------ overlays
func _mk_overlay(width: float) -> Array:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.031373, 0.047059, 0.086275, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(cc)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 0)
	card.add_theme_stylebox_override("panel", _card_sb())
	cc.add_child(card)
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 46)
	mc.add_theme_constant_override("margin_right", 46)
	mc.add_theme_constant_override("margin_top", 38)
	mc.add_theme_constant_override("margin_bottom", 38)
	card.add_child(mc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 15)
	mc.add_child(vb)
	stage.add_child(ov)
	return [ov, vb]


func _build_title_overlay() -> void:
	var parts := _mk_overlay(820.0)
	title_ov = parts[0]
	var vb: VBoxContainer = parts[1]

	var logo := GLabel.new()
	logo.text = "LINKX"
	logo.font_size = 72
	logo.spacing = 22.0
	logo.custom_minimum_size = Vector2(0, 96)
	vb.add_child(logo)

	var sub := _mk_label("9×9 多連方塊重力對決", 26, LK.C_TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var rules := PanelContainer.new()
	rules.add_theme_stylebox_override("panel", _soft_sb(20.0))
	vb.add_child(rules)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 28)
	rm.add_theme_constant_override("margin_right", 28)
	rm.add_theme_constant_override("margin_top", 22)
	rm.add_theme_constant_override("margin_bottom", 22)
	rules.add_child(rm)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	rm.add_child(rv)
	for line in [
		"• 重力支撐規則：方塊落下時，底部每一格都必須有實體支撐（不可懸空）。",
		"• 連線獲勝：八方向（含斜角）連通棋盤任意兩條相對邊界（左↔右 或 上↔下）即刻獲勝。",
		"• 僵局計分：若雙方皆無處可落子，最大連通區塊格數多者勝。",
	]:
		var l := _mk_label(line, 23, LK.C_TEXT_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(680, 0)
		rv.add_child(l)

	var tog := PanelContainer.new()
	tog.add_theme_stylebox_override("panel", _mk_sb(Color(0, 0, 0, 0.35), 20.0,
			Color(1, 1, 1, 0.05), 1.0))
	vb.add_child(tog)
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 8)
	tm.add_theme_constant_override("margin_right", 8)
	tm.add_theme_constant_override("margin_top", 8)
	tm.add_theme_constant_override("margin_bottom", 8)
	tog.add_child(tm)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	tm.add_child(th)
	var b1 := GradButton.new("藍方先手 (You / P1)", GradButton.KIND_GHOST, 24)
	b1.custom_minimum_size = Vector2(0, 66)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b1.accent = LK.C_P1
	b1.pressed.connect(func() -> void: _set_first(0))
	th.add_child(b1)
	var b2 := GradButton.new("金方先手 (CPU / P2)", GradButton.KIND_GHOST, 24)
	b2.custom_minimum_size = Vector2(0, 66)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b2.accent = LK.C_P2
	b2.pressed.connect(func() -> void: _set_first(1))
	th.add_child(b2)
	starter_btns = [b1, b2]

	var cpu := GradButton.new("單人對戰 (VS CPU)", GradButton.KIND_CPU, 30)
	cpu.custom_minimum_size = Vector2(0, 82)
	cpu.pressed.connect(func() -> void: _start_game(false))
	vb.add_child(cpu)

	var pvp := GradButton.new("雙人同機 (2 PLAYERS)", GradButton.KIND_PVP, 30)
	pvp.custom_minimum_size = Vector2(0, 82)
	pvp.pressed.connect(func() -> void: _start_game(true))
	vb.add_child(pvp)

	var quit_app := GradButton.new("退出遊戲", GradButton.KIND_GHOST, 24)
	quit_app.custom_minimum_size = Vector2(0, 58)
	quit_app.pressed.connect(_quit)
	vb.add_child(quit_app)

	var hint := _mk_label("鍵盤 · 滑鼠 · 手柄 · 觸控", 20, LK.C_TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)

	pad_status = _mk_label("", 19, Color(1, 1, 1, 0.38))
	pad_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(pad_status)

	title_buttons = [b1, b2, cpu, pvp, quit_app]


func _build_over_overlay() -> void:
	var parts := _mk_overlay(720.0)
	over_ov = parts[0]
	var vb: VBoxContainer = parts[1]

	over_title = _mk_label("YOU WIN", 56, LK.C_TEXT, true)
	over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(over_title)

	over_reason = _mk_label("", 24, LK.C_TEXT_DIM)
	over_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	over_reason.custom_minimum_size = Vector2(560, 0)
	vb.add_child(over_reason)

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 16)
	vb.add_child(grid)
	var boxes := []
	for p in [1, 2]:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _soft_sb(18.0))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bm := MarginContainer.new()
		bm.add_theme_constant_override("margin_left", 18)
		bm.add_theme_constant_override("margin_right", 18)
		bm.add_theme_constant_override("margin_top", 16)
		bm.add_theme_constant_override("margin_bottom", 16)
		box.add_child(bm)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 6)
		bm.add_child(bv)
		var lbl := _mk_label("", 21, LK.player_main(p))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(lbl)
		var val := _mk_label("0", 52, LK.player_main(p), true)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(val)
		grid.add_child(box)
		boxes.append([lbl, val])
	stat_p2_lbl = boxes[1][0]
	stat_p1 = boxes[0][1]
	stat_p2 = boxes[1][1]
	boxes[0][0].text = "BLUE 最大連通"

	var again := GradButton.new("再來一局", GradButton.KIND_CPU, 30)
	again.custom_minimum_size = Vector2(0, 80)
	again.pressed.connect(func() -> void: _start_game(two_p))
	vb.add_child(again)

	var back := GradButton.new("返回主選單", GradButton.KIND_GHOST, 26)
	back.custom_minimum_size = Vector2(0, 68)
	back.pressed.connect(_show_title)
	vb.add_child(back)

	over_buttons = [again, back]


func _build_pause_overlay() -> void:
	var parts := _mk_overlay(600.0)
	pause_ov = parts[0]
	var vb: VBoxContainer = parts[1]
	var t := _mk_label("已暫停", 48, LK.C_TEXT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var sub := _mk_label("PAUSED", 22, LK.C_TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var resume := GradButton.new("繼續遊戲", GradButton.KIND_CPU, 30)
	resume.custom_minimum_size = Vector2(0, 82)
	resume.pressed.connect(_resume)
	vb.add_child(resume)
	var back := GradButton.new("返回主選單", GradButton.KIND_GHOST, 26)
	back.custom_minimum_size = Vector2(0, 68)
	back.pressed.connect(_show_title)
	vb.add_child(back)

	var quit := GradButton.new("退出遊戲", GradButton.KIND_GHOST, 26)
	quit.custom_minimum_size = Vector2(0, 68)
	quit.pressed.connect(_quit)
	vb.add_child(quit)

	var tip := _mk_label("長按 Start + Select 亦可強制退出", 18, Color(1, 1, 1, 0.35))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)
	pause_buttons = [resume, back, quit]


func _build_touch_bar() -> void:
	touch_bar = Control.new()
	touch_bar.position = Vector2(0, 944)
	touch_bar.size = Vector2(1920, 104)
	touch_bar.visible = false
	touch_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(touch_bar)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 14)
	touch_bar.add_child(hb)
	var defs := [
		["←", 100, func() -> void: _move_col(-1)],
		["→", 100, func() -> void: _move_col(1)],
		["↑", 100, func() -> void: _select_shape(-1)],
		["↓", 100, func() -> void: _select_shape(1)],
		["旋轉", 176, _rotate],
		["落下", 176, _try_drop],
	]
	for d in defs:
		var b := GradButton.new(String(d[0]), GradButton.KIND_TOUCH, 30)
		b.custom_minimum_size = Vector2(float(d[1]), 92)
		b.radius = 16.0
		b.pressed.connect(d[2])
		hb.add_child(b)


# ==================================================================== input
## Joypad button map.  Overridable with conf/buttons.cfg next to the executable
## (or res://conf/buttons.cfg in the editor), so a pad whose face buttons are
## wired the other way round can be fixed on the device without a rebuild.
## Values are Godot JoyButton ids: A0 B1 X2 Y3 BACK4 GUIDE5 START6 LSTICK7
## RSTICK8 LB9 RB10 DPAD_UP11 DPAD_DOWN12 DPAD_LEFT13 DPAD_RIGHT14
var pad_map := {
	"left": [JOY_BUTTON_DPAD_LEFT],
	"right": [JOY_BUTTON_DPAD_RIGHT],
	"up": [JOY_BUTTON_DPAD_UP],
	"down": [JOY_BUTTON_DPAD_DOWN],
	"drop": [JOY_BUTTON_A, JOY_BUTTON_Y],
	"rotate": [JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER],
	"rotate_ccw": [JOY_BUTTON_LEFT_SHOULDER],
	"menu": [JOY_BUTTON_START],
	"cancel": [JOY_BUTTON_BACK],
}
var pad_debug := false


func _pad_config_path() -> String:
	var dir := OS.get_executable_path().get_base_dir()
	var p := dir.path_join("conf/buttons.cfg")
	if FileAccess.file_exists(p):
		return p
	if FileAccess.file_exists("res://conf/buttons.cfg"):
		return "res://conf/buttons.cfg"
	return ""


func _load_pad_config() -> void:
	var path := _pad_config_path()
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	print("[pad] buttons.cfg: ", path)
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var eq := line.find("=")
		if eq <= 0:
			continue
		var key := line.substr(0, eq).strip_edges().to_lower()
		var raw := line.substr(eq + 1).strip_edges()
		if not pad_map.has(key):
			continue
		var ids: Array = []
		for part in raw.split(",", false):
			if part.strip_edges().is_valid_int():
				ids.append(int(part.strip_edges()))
		if not ids.is_empty():
			pad_map[key] = ids
			print("[pad] override %s = %s" % [key, str(ids)])


func _add_action(name: String, keys: Array, btns: Array, axis: Array = []) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, 0.45)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = int(k)
		InputMap.action_add_event(name, e)
	for b in btns:
		var je := InputEventJoypadButton.new()
		je.device = -1          # match the pad whatever slot it enumerates as
		je.button_index = int(b)
		InputMap.action_add_event(name, je)
	if axis.size() == 2:
		var jm := InputEventJoypadMotion.new()
		jm.device = -1
		jm.axis = int(axis[0])
		jm.axis_value = float(axis[1])
		InputMap.action_add_event(name, jm)


func _setup_actions() -> void:
	_load_pad_config()
	pad_debug = OS.get_environment("LINKX_PAD_DEBUG") == "1"
	# extra WASD / JKL keys: some handhelds pipe the pad through a keyboard
	# mapper (gptokeyb etc.) instead of exposing a real joypad
	_add_action("lk_left", [KEY_LEFT, KEY_A], pad_map["left"] + [JOY_BUTTON_DPAD_LEFT],
			[JOY_AXIS_LEFT_X, -1.0])
	_add_action("lk_right", [KEY_RIGHT, KEY_D], pad_map["right"] + [JOY_BUTTON_DPAD_RIGHT],
			[JOY_AXIS_LEFT_X, 1.0])
	_add_action("lk_up", [KEY_UP, KEY_W], pad_map["up"] + [JOY_BUTTON_DPAD_UP],
			[JOY_AXIS_LEFT_Y, -1.0])
	_add_action("lk_down", [KEY_DOWN, KEY_S], pad_map["down"] + [JOY_BUTTON_DPAD_DOWN],
			[JOY_AXIS_LEFT_Y, 1.0])
	_add_action("lk_rotate", [KEY_Z, KEY_K], pad_map["rotate"])
	_add_action("lk_rotate_ccw", [KEY_L], pad_map["rotate_ccw"])
	_add_action("lk_drop", [KEY_X, KEY_SPACE, KEY_ENTER, KEY_J], pad_map["drop"])
	_add_action("lk_menu", [KEY_ESCAPE], pad_map["menu"])
	_add_action("lk_cancel", [KEY_BACKSPACE], pad_map["cancel"])
	_log_pads()


func _log_pads() -> void:
	var pads := Input.get_connected_joypads()
	print("[pad] connected: ", pads)
	for i in pads:
		print("[pad] #%d %s  guid=%s" % [i, Input.get_joy_name(i), Input.get_joy_guid(i)])
	if pads.is_empty():
		print("[pad] 冇偵測到手掣（鍵盤/滑鼠/觸控仍然可用）")
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _update_pad_status() -> void:
	if pad_status == null:
		return
	var pads := Input.get_connected_joypads()
	var txt := ""
	if pads.is_empty():
		txt = "手掣：未偵測到（仍可用鍵盤／滑鼠／觸控）"
	else:
		var names := PackedStringArray()
		for i in pads:
			names.append("%s (#%d)" % [Input.get_joy_name(i), i])
		txt = "手掣：" + " · ".join(names)
	if pad_status.text != txt:
		pad_status.text = txt


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	print("[pad] device %d %s" % [device, "connected" if connected else "disconnected"])
	_log_pads()
	_update_pad_status()


func _input(event: InputEvent) -> void:
	if not pad_debug:
		return
	if event is InputEventJoypadButton and event.pressed:
		print("[pad] button %d" % event.button_index)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.6:
		print("[pad] axis %d = %.2f" % [event.axis, event.axis_value])


## Raw joypad polling: works even if the InputMap binding misses the pad
## (device id, odd button numbering) — the D-pad, the left stick and the
## hat-as-buttons variants are all folded into one -1..1 value per axis.
func _raw_pad_axis(axis: int) -> float:
	var best := 0.0
	for dev in Input.get_connected_joypads():
		var a := 0.0
		if axis == 0:
			a = Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
				a = -1.0
			elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
				a = 1.0
		else:
			a = Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
				a = -1.0
			elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
				a = 1.0
		if absf(a) > absf(best):
			best = a
	return best


func _dir(axis: int) -> float:
	var v := Input.get_axis("lk_left" if axis == 0 else "lk_up",
			"lk_right" if axis == 0 else "lk_down")
	var raw := _raw_pad_axis(axis)
	if absf(raw) > absf(v):
		v = raw
	return v


func _step_dir(id: int, value: float, delta: float, cb: Callable) -> void:
	var st: Dictionary = dir_state[id]
	var d := 0
	if value > 0.55:
		d = 1
	elif value < -0.55:
		d = -1
	if d == 0:
		st["dir"] = 0
		st["t"] = 0.0
		return
	if d != int(st["dir"]):
		st["dir"] = d
		st["t"] = DIR_DELAY
		cb.call(d)
	else:
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) <= 0.0:
			st["t"] = DIR_REPEAT
			cb.call(d)


func _force_quit_combo(delta: float) -> void:
	# Start + Select（或鍵盤 Esc + Backspace）長按 0.6 秒 → 強制退出
	var held := Input.is_action_pressed("lk_menu") and Input.is_action_pressed("lk_cancel")
	if not held:
		for dev in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_START) \
					and Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK):
				held = true
				break
	if not held:
		_exit_hold = 0.0
		return
	_exit_hold += delta
	if _exit_hold >= 0.6:
		print("[quit] Start+Select 長按 -> 退出")
		_quit()


func _process(delta: float) -> void:
	_force_quit_combo(delta)
	_pad_tick += delta
	if _pad_tick > 1.0:
		_pad_tick = 0.0
		_update_pad_status()
	if toast_t > 0.0:
		toast_t -= delta
		if toast_t <= 0.0:
			toast.text = ""
	if mode == Mode.PLAY:
		_poll_play(delta)
	else:
		_poll_menu(delta)
	_sync_board()


func _poll_play(delta: float) -> void:
	_step_dir(0, _dir(0), delta, _move_col)
	_step_dir(1, _dir(1), delta, _select_shape)
	if Input.is_action_just_pressed("lk_rotate"):
		_rotate(1)
	if Input.is_action_just_pressed("lk_rotate_ccw"):
		_rotate(-1)
	if Input.is_action_just_pressed("lk_drop"):
		_try_drop()
	if Input.is_action_just_pressed("lk_menu") or Input.is_action_just_pressed("ui_cancel"):
		_open_pause()


func _poll_menu(delta: float) -> void:
	_step_dir(1, _dir(1), delta, _menu_move)
	_step_dir(0, _dir(0), delta, _menu_horizontal)
	if Input.is_action_just_pressed("lk_drop"):
		_menu_activate()
	if Input.is_action_just_pressed("lk_cancel") or Input.is_action_just_pressed("lk_menu") \
			or Input.is_action_just_pressed("ui_cancel"):
		_menu_cancel()


func _menu_activate() -> void:
	if menu.is_empty():
		return
	snd.click()
	menu[menu_i].activate()


func _menu_cancel() -> void:
	if mode == Mode.PAUSE:
		_resume()


func _menu_move(d: int) -> void:
	if menu.is_empty():
		return
	menu_i = wrapi(menu_i + d, 0, menu.size())
	_update_focus()
	snd.move()


func _menu_horizontal(d: int) -> void:
	# left/right only walks between the two first-player buttons
	if mode != Mode.TITLE or menu_i >= starter_btns.size():
		return
	var ni := clampi(menu_i + (1 if d > 0 else -1), 0, starter_btns.size() - 1)
	if ni != menu_i:
		menu_i = ni
		_set_first(ni)
		_update_focus()


func _set_menu(buttons: Array, index: int) -> void:
	menu = buttons
	menu_i = clampi(index, 0, maxi(buttons.size() - 1, 0))
	_update_focus()


func _update_focus() -> void:
	for i in range(menu.size()):
		menu[i].focused = (i == menu_i)
		menu[i].queue_redraw()


# ================================================================ game flow
func _show_title() -> void:
	run_id += 1
	mode = Mode.TITLE
	busy = false
	title_ov.visible = true
	over_ov.visible = false
	pause_ov.visible = false
	pill.text = "LINKX"
	pill.glowing = false
	pill.accent = LK.C_TEXT
	_set_toast("")
	_set_menu(title_buttons, 2)


func _start_game(two_players: bool) -> void:
	run_id += 1
	engine.reset()
	selw = [0, 0]
	oiw = [0, 0]
	two_p = two_players
	engine.turn = first_turn
	sel_col = 4
	mode = Mode.PLAY
	busy = false
	board.clear_fx()
	board.win_cells = []
	title_ov.visible = false
	over_ov.visible = false
	pause_ov.visible = false
	tray_titles[1].text = "GOLD (P2)" if two_p else "CPU (P2)"
	_set_toast("")
	_advance_sel(1)
	_advance_sel(2)
	_refresh_hud()
	if engine.turn == 1 and not two_p:
		_cpu_turn()


func _set_first(v: int, silent: bool = false) -> void:
	first_turn = v
	for i in range(starter_btns.size()):
		starter_btns[i].toggled = (i == v)
	if not silent:
		snd.click()


func _advance_sel(who: int) -> void:
	var p := who - 1
	var guard := 0
	while int(engine.inv[p][selw[p]]) == 0 and guard < 8:
		selw[p] = (int(selw[p]) + 1) % 7
		guard += 1
	oiw[p] = 0


func _human_act() -> bool:
	if mode != Mode.PLAY or busy:
		return false
	return two_p or engine.turn == 0


func _sync_board() -> void:
	board.engine = engine
	board.play_mode = mode == Mode.PLAY
	board.sel_shape = int(selw[engine.turn])
	board.sel_orient = int(oiw[engine.turn])
	board.sel_col = sel_col
	board.show_ghost = mode == Mode.PLAY and (two_p or engine.turn == 0)


func _refresh_hud() -> void:
	if mode != Mode.PLAY:
		return
	var t := engine.turn
	if two_p:
		pill.text = "P1 TURN (BLUE)" if t == 0 else "P2 TURN (GOLD)"
	else:
		pill.text = "YOUR TURN" if t == 0 else "CPU THINKING..."
	pill.accent = LK.player_main(t + 1)
	pill.glowing = true
	_refresh_trays()


func _refresh_trays() -> void:
	for p in range(2):
		var act := mode == Mode.PLAY and engine.turn == p
		var mc := LK.player_main(p + 1)
		var sb: StyleBoxFlat = tray_panels[p].get_theme_stylebox("panel")
		sb.border_color = Color(mc.r, mc.g, mc.b, 0.5) if act else LK.C_BORDER
		sb.shadow_color = Color(mc.r, mc.g, mc.b, 0.13) if act else Color(0, 0, 0, 0)
		sb.shadow_size = 22 if act else 0
		for s in range(7):
			var it: TrayItem = tray_items[p][s]
			var cnt := int(engine.inv[p][s])
			var sel := int(selw[p]) == s and cnt > 0
			it.count = cnt
			it.selected = sel
			it.orient_idx = int(oiw[p]) if sel else 0


func _set_toast(t: String) -> void:
	toast.text = t
	toast_t = 2.2 if t != "" else 0.0


func _on_column_changed(c: int) -> void:
	if not _human_act():
		return
	if c != sel_col:
		sel_col = c
		snd.move()


func _on_tray_pick(idx: int) -> void:
	if not _human_act():
		return
	var p := engine.turn
	if int(engine.inv[p][idx]) == 0:
		return
	if int(selw[p]) == idx:
		_rotate()
		return
	selw[p] = idx
	oiw[p] = 0
	snd.move()
	_refresh_trays()


func _move_col(d: int) -> void:
	if not _human_act():
		return
	var nc := clampi(sel_col + d, 0, 8)
	if nc != sel_col:
		sel_col = nc
		snd.move()


func _select_shape(d: int) -> void:
	if not _human_act():
		return
	var p := engine.turn
	var guard := 0
	while true:
		selw[p] = (int(selw[p]) + d + 7) % 7
		guard += 1
		if int(engine.inv[p][selw[p]]) > 0 or guard >= 8:
			break
	oiw[p] = 0
	snd.move()
	_refresh_trays()


func _rotate(dir: int = 1) -> void:
	if mode == Mode.TITLE:
		return
	if mode == Mode.PLAY and not _human_act():
		return
	var p := engine.turn
	var s := int(selw[p])
	var n: int = LinkxEngine.ors[s].size()
	oiw[p] = wrapi(int(oiw[p]) + dir, 0, n)
	snd.rotate()
	_refresh_trays()


func _try_drop() -> void:
	if not _human_act():
		return
	var who := engine.turn + 1
	var s := int(selw[engine.turn])
	var o := int(oiw[engine.turn])
	var r := engine.fit(s, o, sel_col)
	if r < 0:
		snd.invalid()
		board.shake = 7.0
		_set_toast("無法放置：下方必須有完整支撐且不超出頂部")
		return
	_set_toast("")
	_do_place(who, s, o, sel_col, r)


func _do_place(who: int, s: int, o: int, a: int, r: int) -> void:
	engine.place(s, o, a, r, who)
	snd.drop()
	var cells: Array = []
	for d: Vector2i in LinkxEngine.ors[s][o]:
		cells.append(Vector2i(a + d.x, r + d.y))
	board.spawn_drop(cells, who)
	var w := engine.check_wins(who)
	if not w.is_empty():
		var axis := String(w["axis"])
		var group: Array = []
		for i in w["group"]:
			group.append(int(i))
		_finish(who, "成功連通左右邊界！" if axis == "lr" else "成功連通上下邊界！", group)
		return
	_advance_sel(who)
	_next_turn()


func _next_turn() -> void:
	var cur := engine.turn + 1
	var other := 3 - cur
	if engine.has_move(other):
		engine.turn = 1 - engine.turn
		_refresh_hud()
		if engine.turn == 1 and not two_p:
			_cpu_turn()
	elif engine.has_move(cur):
		_set_toast("對手無處可落子 — 跳過回合 (PASS)")
		_refresh_hud()
		if engine.turn == 1 and not two_p:
			_cpu_turn()
	else:
		var g1 := engine.big_group(1)
		var g2 := engine.big_group(2)
		if g1 > g2:
			_finish(1, "雙方無棋可走，藍方以最大連通 (%d vs %d) 獲勝！" % [g1, g2])
		elif g2 > g1:
			_finish(2, "雙方無棋可走，金方以最大連通 (%d vs %d) 獲勝！" % [g2, g1])
		else:
			_finish(3, "雙方無棋可走且最大連通同為 %d 格，平局！" % g1)


func _cpu_turn() -> void:
	if mode != Mode.PLAY or two_p or engine.turn != 1:
		return
	var rid := run_id
	busy = true
	_refresh_hud()
	await get_tree().create_timer(0.42).timeout
	if rid != run_id or mode != Mode.PLAY or engine.turn != 1:
		return
	var m := ai.ai_pick(2)
	busy = false
	if m.is_empty():
		_next_turn()
		return
	selw[1] = int(m["s"])
	oiw[1] = int(m["o"])
	sel_col = int(m["a"])
	_refresh_trays()
	_do_place(2, int(m["s"]), int(m["o"]), int(m["a"]), int(m["r"]))


func _finish(winner: int, reason: String, group: Array = []) -> void:
	mode = Mode.OVER
	busy = false
	board.win_cells = group
	board.show_ghost = false
	over_title.text = ""
	if winner == 1:
		over_title.text = "BLUE (P1) WINS!" if two_p else "YOU WIN!"
		over_title.add_theme_color_override("font_color", LK.C_P1)
		snd.win()
	elif winner == 2:
		over_title.text = "GOLD (P2) WINS!" if two_p else "CPU WINS"
		over_title.add_theme_color_override("font_color", LK.C_P2)
		if two_p:
			snd.win()
		else:
			snd.lose()
	else:
		over_title.text = "DRAW GAME"
		over_title.add_theme_color_override("font_color", LK.C_TEXT)
	stat_p1.text = str(engine.big_group(1))
	stat_p2.text = str(engine.big_group(2))
	stat_p2_lbl.text = "P2 最大連通" if two_p else "CPU 最大連通"
	over_reason.text = "%s  (藍 %d · 金 %d)" % [reason, engine.big_group(1), engine.big_group(2)]
	_refresh_trays()
	var rid := run_id
	await get_tree().create_timer(0.95 if group.size() > 0 else 0.35).timeout
	if rid != run_id:
		return
	over_ov.visible = true
	_set_menu(over_buttons, 0)


func _open_pause() -> void:
	if mode != Mode.PLAY:
		return
	run_id += 1
	mode = Mode.PAUSE
	pause_ov.visible = true
	_set_menu(pause_buttons, 0)


func _resume() -> void:
	if mode != Mode.PAUSE:
		return
	mode = Mode.PLAY
	pause_ov.visible = false
	_refresh_hud()
	if engine.turn == 1 and not two_p:
		_cpu_turn()


func _quit() -> void:
	run_id += 1
	if is_inside_tree():
		get_tree().quit()


func _toggle_sound() -> void:
	muted = not muted
	snd.muted = muted
	sound_btn.label_text = "音效 關" if muted else "音效 開"
	sound_btn.queue_redraw()
	if not muted:
		snd.click()


# ============================================================ debug capture
func _capture_if_requested() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture="):
			dir = a.trim_prefix("--capture=")
	if dir == "":
		return
	_capture_flow(dir)


func _shot(dir: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("shot ", name)


## Screenshot-only position: a plausible mid-game skyline, verified win-free.
func _demo_board() -> void:
	engine.reset()
	two_p = false
	engine.turn = 0
	var cols := {
		0: [1, 1],
		1: [1, 2],
		2: [2, 2, 2],
		3: [1, 1, 1, 1],
		4: [2],
		5: [2, 2, 1],
		6: [1, 2, 2, 2],
		7: [2, 1],
		8: [2, 2, 2, 2],
	}
	for c in range(9):
		var stack: Array = cols[c]
		for i in range(stack.size()):
			var row := 8 - i
			engine.bd[row * 9 + c] = int(stack[i])
		engine.h[c] = stack.size()
	engine.inv = [[2, 1, 1, 2, 1, 1, 1], [1, 1, 2, 0, 2, 1, 0]]
	selw = [6, 4]
	oiw = [0, 0]
	sel_col = 4
	# pick a piece + column that really fits so the ghost preview is the blue one
	var found := false
	for s_idx in [6, 5, 4, 3, 2, 1, 0]:
		for o_idx in range(LinkxEngine.ors[s_idx].size()):
			for a_idx in [4, 3, 5, 2, 6, 1, 7, 0, 8]:
				if engine.fit(s_idx, o_idx, a_idx) >= 0:
					selw[0] = s_idx
					oiw[0] = o_idx
					sel_col = a_idx
					found = true
					break
			if found:
				break
		if found:
			break
	tray_titles[1].text = "CPU (P2)"
	board.clear_fx()
	_refresh_hud()
	_refresh_trays()


func _capture_flow(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(0.6).timeout
	await _shot(dir, "01_title")

	# staged mid-game position (balanced, no win yet) for the screenshots
	_show_title()
	_start_game(false)
	await get_tree().create_timer(0.35).timeout
	_demo_board()
	await get_tree().create_timer(0.5).timeout
	await _shot(dir, "02_play")
	touch_bar.visible = true
	hints_bar.visible = false
	await get_tree().create_timer(0.25).timeout
	await _shot(dir, "03_play_touch")
	touch_bar.visible = false
	hints_bar.visible = true

	# finished game -> result overlay
	engine.bd.fill(0)
	for c in range(9):
		engine.bd[8 * 9 + c] = 1
		engine.h[c] = 1
	for c in range(5):
		engine.bd[6 * 9 + c] = 2
	engine.bd[7 * 9 + 3] = 2
	var g: Array = []
	for c in range(9):
		g.append(8 * 9 + c)
	_finish(1, "成功連通左右邊界！", g)
	await get_tree().create_timer(1.5).timeout
	await _shot(dir, "04_over")

	_show_title()
	await get_tree().create_timer(0.2).timeout
	_start_game(true)
	await get_tree().create_timer(0.3).timeout
	_open_pause()
	await get_tree().create_timer(0.3).timeout
	await _shot(dir, "05_pause")
	get_tree().quit()
