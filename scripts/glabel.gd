class_name GLabel
extends Control

## Text whose colour runs along a gradient (like background-clip:text in CSS).

var text := "":
	set(v):
		text = v
		_fit()
var font_size := 54
var colors := PackedColorArray([LK.C_P1, Color("e2e8f0"), LK.C_P2])
var spacing := 16.0
var use_font: Font = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _f() -> Font:
	return use_font if use_font != null else Art.bold()


func _fit() -> void:
	var f := _f()
	var w := 0.0
	for i in range(text.length()):
		w += f.get_char_size(text.unicode_at(i), font_size).x + spacing
	if text.length() > 0:
		w -= spacing
	custom_minimum_size = Vector2(w, f.get_height(font_size))
	queue_redraw()


func _draw() -> void:
	var f := _f()
	var total := 0.0
	var widths: Array = []
	for i in range(text.length()):
		var cw := f.get_char_size(text.unicode_at(i), font_size).x
		widths.append(cw)
		total += cw + spacing
	if text.length() > 0:
		total -= spacing
	var x := (size.x - total) * 0.5
	var base := (size.y + f.get_ascent(font_size) - f.get_descent(font_size)) * 0.5
	var n := maxi(text.length() - 1, 1)
	for i in range(text.length()):
		var t := float(i) / float(n)
		var col := _ramp(t)
		draw_string(f, Vector2(x, base), String.chr(text.unicode_at(i)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		x += float(widths[i]) + spacing


func _ramp(t: float) -> Color:
	if colors.size() == 0:
		return LK.C_TEXT
	if colors.size() == 1:
		return colors[0]
	var seg := t * float(colors.size() - 1)
	var i := clampi(int(floor(seg)), 0, colors.size() - 2)
	return colors[i].lerp(colors[i + 1], clampf(seg - float(i), 0.0, 1.0))
