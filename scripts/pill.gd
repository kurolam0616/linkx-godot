class_name LkPill
extends Control

## Turn indicator pill: glass background, accent border + glow when it is a
## player's turn.

var text := "":
	set(v):
		text = v
		_fit()
var accent := LK.C_P1:
	set(v):
		accent = v
		queue_redraw()
var glowing := false:
	set(v):
		glowing = v
		queue_redraw()
var font_size := 30


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(260, 62)


func _fit() -> void:
	var f := Art.bold()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	custom_minimum_size = Vector2(maxf(240.0, w + 84.0), 62.0)
	queue_redraw()


func _draw() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = LK.C_PANEL
	sb.set_corner_radius_all(int(size.y * 0.5))
	sb.set_border_width_all(int(2))
	sb.border_color = LK.C_BORDER
	if glowing:
		sb.border_color = accent
		sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.45)
		sb.shadow_size = 16
	draw_style_box(sb, Rect2(Vector2.ZERO, size))
	var f := Art.bold()
	var ts := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var asc := f.get_ascent(font_size)
	var desc := f.get_descent(font_size)
	var pos := Vector2((size.x - ts.x) * 0.5, (size.y + asc - desc) * 0.5)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
			accent if glowing else LK.C_TEXT)
