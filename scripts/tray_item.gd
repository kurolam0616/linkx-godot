class_name TrayItem
extends Control

## One row of the piece tray: mini polyomino preview + remaining count.

signal picked(idx: int)

var shape_idx := 0
var orient_idx := 0
var count := 2:
	set(v):
		count = v
		queue_redraw()
var selected := false:
	set(v):
		selected = v
		queue_redraw()
var player := 1
var hovered := false:
	set(v):
		hovered = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	mouse_entered.connect(func() -> void: hovered = true)
	mouse_exited.connect(func() -> void: hovered = false)


func _draw() -> void:
	var main_col := LK.player_main(player)
	var dim := count == 0
	var alpha := 0.25 if dim else 1.0

	var bg := Color(1, 1, 1, 0.02)
	if hovered and not dim:
		bg = Color(1, 1, 1, 0.08)
	if selected:
		bg = Color(main_col.r, main_col.g, main_col.b, 0.16)
	draw_style_box(_sb(bg, 15.0), Rect2(Vector2.ZERO, size))
	if selected:
		var b := _sb(Color(0, 0, 0, 0), 15.0)
		b.draw_center = false
		b.set_border_width_all(int(2))
		b.border_color = Color(main_col.r, main_col.g, main_col.b, alpha)
		draw_style_box(b, Rect2(Vector2.ZERO, size))

	# mini polyomino
	var unit := 16.5
	var cells: Array = LinkxEngine.ors[shape_idx][orient_idx]
	var minx := 99
	var maxx := -99
	var miny := 99
	var maxy := -99
	for c: Vector2i in cells:
		minx = mini(minx, c.x)
		maxx = maxi(maxx, c.x)
		miny = mini(miny, c.y)
		maxy = maxi(maxy, c.y)
	var pw := float(maxx - minx + 1) * unit
	var ph := float(maxy - miny + 1) * unit
	var ox := 18.0 + (69.0 - pw) * 0.5
	var oy := (size.y - ph) * 0.5
	for c: Vector2i in cells:
		var rect := Rect2(ox + (c.x - minx) * unit + 1.0, oy + (c.y - miny) * unit + 1.0,
				unit - 2.0, unit - 2.0)
		draw_style_box(_sb(Color(main_col.r, main_col.g, main_col.b, alpha), 4.5), rect)

	# count
	var f := Art.bold()
	var txt := "×%d" % count
	var fs := 24
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := f.get_ascent(fs)
	var desc := f.get_descent(fs)
	draw_string(f, Vector2(size.x - 18.0 - w, (size.y + asc - desc) * 0.5), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Color(LK.C_TEXT_DIM.r, LK.C_TEXT_DIM.g, LK.C_TEXT_DIM.b, alpha))


func _sb(col: Color, r: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(r))
	return sb


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT and count > 0:
		picked.emit(shape_idx)
