class_name GradButton
extends Control

## Button that paints itself: rounded gradient (shader), glass border,
## hover/focus highlight and a soft glow. The caption lives in a child Label so
## it is composited above the gradient quad.

signal pressed

const KIND_CPU := "cpu"
const KIND_PVP := "pvp"
const KIND_GHOST := "ghost"
const KIND_ICON := "icon"
const KIND_TOUCH := "touch"

var label_text := "":
	set(v):
		label_text = v
		_refresh()
var kind := KIND_GHOST
var font_size := 30
var radius := 18.0
var focused := false:
	set(v):
		focused = v
		_refresh()
var hovered := false:
	set(v):
		hovered = v
		_refresh()
var pressed_now := false
var accent := Color(0, 0, 0, 0):
	set(v):
		accent = v
		_refresh()
var toggled := false:
	set(v):
		toggled = v
		_refresh()
var glow := false

var _rect: ColorRect
var _label: Label
var _mat: ShaderMaterial
var _text_color := LK.C_TEXT


func _init(txt: String = "", k: String = KIND_GHOST, fs: int = 30) -> void:
	label_text = txt
	kind = k
	font_size = fs
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/round_grad.gdshader")
	_rect = ColorRect.new()
	_rect.color = Color.WHITE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.material = _mat
	add_child(_rect)

	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", Art.bold())
	_label.add_theme_font_size_override("font_size", font_size)
	add_child(_label)

	resized.connect(_refresh)
	mouse_entered.connect(func() -> void: hovered = true)
	mouse_exited.connect(func() -> void: hovered = false)
	_refresh()


func _refresh() -> void:
	if _mat == null:
		return
	var c0 := LK.C_PANEL
	var c1 := LK.C_PANEL
	var border := LK.C_BORDER
	var bw := 1.5
	var txt := LK.C_TEXT
	match kind:
		KIND_CPU:
			c0 = LK.C_BTN_CPU_A
			c1 = LK.C_BTN_CPU_B
			border = Color(1, 1, 1, 0.0)
			bw = 0.0
			txt = LK.C_BTN_CPU_TXT
		KIND_PVP:
			c0 = LK.C_BTN_PVP_A
			c1 = LK.C_BTN_PVP_B
			border = Color(1, 1, 1, 0.0)
			bw = 0.0
			txt = LK.C_BTN_PVP_TXT
		KIND_TOUCH:
			c0 = Color(0.0627, 0.0941, 0.1647, 0.94)
			c1 = Color(0.0863, 0.1255, 0.2078, 0.94)
			border = Color(1, 1, 1, 0.22)
			bw = 2.0
			txt = LK.C_TEXT
		_:
			c0 = LK.C_PANEL
			c1 = LK.C_PANEL
			border = LK.C_BORDER
			bw = 1.5
			txt = LK.C_TEXT
	if toggled:
		c0 = Color(accent.r, accent.g, accent.b, 0.26)
		c1 = Color(accent.r, accent.g, accent.b, 0.14)
		border = accent
		bw = 2.5
		txt = accent
	var bright := 0.0
	if pressed_now:
		bright = -0.06
	elif focused:
		bright = 0.10
	elif hovered:
		bright = 0.06
	if kind == KIND_CPU or kind == KIND_PVP:
		if focused:
			bw = 3.0
			border = Color(1, 1, 1, 0.95)
		elif hovered:
			bw = 2.0
			border = Color(1, 1, 1, 0.55)
	_mat.set_shader_parameter("c0", c0)
	_mat.set_shader_parameter("c1", c1)
	_mat.set_shader_parameter("border_color", border)
	_mat.set_shader_parameter("border_w", bw)
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("bsize", size)
	_mat.set_shader_parameter("brightness", bright)
	_text_color = txt
	if _label != null:
		_label.text = label_text
		_label.add_theme_font_size_override("font_size", font_size)
		_label.add_theme_color_override("font_color", txt)
	queue_redraw()


func _draw() -> void:
	if glow:
		var g := Art.blob(accent if accent.a > 0.0 else LK.C_P1_GLOW)
		var infl := Vector2(34, 34)
		draw_texture_rect(g, Rect2(-infl, size + infl * 2.0), false)
	if focused:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.draw_center = false
		sb.set_corner_radius_all(int(radius + 6.0))
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.30)
		draw_style_box(sb, Rect2(Vector2(-8, -8), size + Vector2(16, 16)))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressed_now = true
			_refresh()
		elif pressed_now:
			pressed_now = false
			_refresh()
			if Rect2(Vector2.ZERO, size).has_point(event.position):
				pressed.emit()
	elif event is InputEventScreenTouch and event.pressed:
		pressed.emit()


func activate() -> void:
	pressed.emit()
