class_name BoardView
extends Control

## The 9x9 arena: grid, tiles with baked gradients + glow, ghost preview,
## drop/particle animations and the winning connection line.
##
## This control draws ONLY the board contents and clips them, exactly like the
## original <canvas>: the glass panel + shadow live in the PanelContainer above,
## and a falling tile never bleeds over the trays/header.

signal column_changed(c: int)
signal drop_requested
signal rotate_requested

const C := LK.CELL
const B := LK.BOARD

var engine: LinkxEngine = null
var sel_shape := 0
var sel_orient := 0
var sel_col := 4
var show_ghost := false
var play_mode := false
var win_cells: Array = []

var pulse := 0.0
var drops: Array = []
var particles: Array = []
var shake := 0.0

var _cache := {}
## Escape hatch for GPUs whose blending looks wrong: LINKX_NO_GLOW=1 kills the
## outer glow (tiles become plain rounded blocks, everything else unchanged).
var no_glow := false


func _init() -> void:
	no_glow = OS.get_environment("LINKX_NO_GLOW") == "1"
	custom_minimum_size = Vector2(LK.BOARD, LK.BOARD)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _sb(col: Color, r: float) -> StyleBoxFlat:
	var key := "%s|%d" % [col.to_html(true), int(r)]
	if _cache.has(key):
		return _cache[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(maxi(int(r), 0))
	sb.anti_aliasing = true
	_cache[key] = sb
	return sb


func _process(delta: float) -> void:
	var f := delta * 60.0
	pulse += delta * 2.4
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		d["yoff"] = float(d["yoff"]) + float(d["vy"]) * f
		d["vy"] = float(d["vy"]) + 6.75 * f
		if float(d["yoff"]) >= 0.0:
			drops.remove_at(i)
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["x"] = float(p["x"]) + float(p["vx"]) * f
		p["y"] = float(p["y"]) + float(p["vy"]) * f
		p["vy"] = float(p["vy"]) + 0.18 * f
		p["a"] = float(p["a"]) - 0.03 * f
		if float(p["a"]) <= 0.0:
			particles.remove_at(i)
	if shake > 0.2:
		shake *= pow(0.78, f)
	else:
		shake = 0.0
	queue_redraw()


func spawn_drop(cells: Array, who: int) -> void:
	var col := LK.player_main(who)
	for cell: Vector2i in cells:
		drops.append({"c": cell.x, "r": cell.y, "yoff": -float(cell.y) * C - 60.0,
				"vy": 18.0, "who": who})
		var cx := float(cell.x) * C + C * 0.5
		var cy := float(cell.y + 1) * C
		for _i in range(6):
			particles.append({
				"x": cx + randf_range(-18.0, 18.0),
				"y": cy,
				"vx": randf_range(-2.6, 2.6) * 1.5,
				"vy": (-randf() * 2.5 - 0.5) * 1.5,
				"col": col, "a": 1.0, "size": randf_range(2.0, 5.0) * 1.2})
	shake = 9.0


func clear_fx() -> void:
	drops.clear()
	particles.clear()
	shake = 0.0


func _draw() -> void:
	if engine == null:
		return

	if shake > 0.2:
		draw_set_transform(Vector2(randf_range(-shake, shake),
				randf_range(-shake, shake)) * 0.5)

	# board backdrop
	draw_style_box(_sb(LK.C_BOARD_BG, 15.0), Rect2(0, 0, B, B))
	# edge connection guides
	draw_rect(Rect2(0, 0, 6, B), Color(0.219608, 0.741176, 0.972549, 0.07))
	draw_rect(Rect2(B - 6, 0, 6, B), Color(0.219608, 0.741176, 0.972549, 0.07))
	draw_rect(Rect2(0, 0, B, 6), Color(0.984314, 0.749020, 0.141176, 0.07))
	draw_rect(Rect2(0, B - 6, B, 6), Color(0.984314, 0.749020, 0.141176, 0.07))

	# grid
	var cell_plain := _sb(Color(1, 1, 1, 0.022), 10.5)
	var cell_hi := _sb(Color(1, 1, 1, 0.055), 10.5)
	var border := _sb(Color(0, 0, 0, 0), 10.5)
	border.draw_center = false
	border.set_border_width_all(2)
	border.border_color = Color(1, 1, 1, 0.045)
	for r in range(9):
		for c in range(9):
			var rect := Rect2(float(c) * C + 4.5, float(r) * C + 4.5, C - 9.0, C - 9.0)
			draw_style_box(cell_hi if (c == sel_col and play_mode) else cell_plain, rect)
			draw_style_box(border, rect)

	# tiles
	var drop_map := {}
	for d: Dictionary in drops:
		drop_map[Vector2i(d["c"], d["r"])] = float(d["yoff"])
	var win_set := {}
	for i in win_cells:
		win_set[int(i)] = true
	var tiles: Array = []
	for r in range(9):
		for c in range(9):
			var v := engine.get_cell(c, r)
			if v > 0:
				tiles.append([c, r, v, float(drop_map.get(Vector2i(c, r), 0.0)),
						win_set.has(r * 9 + c)])
	# two passes: every glow first, then every tile face.  A single pass would
	# paint each tile's glow over its neighbour's face, which reads as washed-out
	# / semi-transparent tiles in dense stacks.
	for t: Array in tiles:
		_draw_tile_glow(t[0], t[1], t[2], t[3], t[4])
	for t: Array in tiles:
		_draw_tile_face(t[0], t[1], t[2], t[3], t[4])

	# winning connection line
	if not win_cells.is_empty():
		var pts: Array = []
		for i in win_cells:
			pts.append(Vector2i(int(i) % 9, int(i) / 9))
		for i in range(pts.size()):
			for j in range(i + 1, pts.size()):
				var a: Vector2i = pts[i]
				var b: Vector2i = pts[j]
				if absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1:
					var p1 := Vector2(float(a.x) * C + C * 0.5, float(a.y) * C + C * 0.5)
					var p2 := Vector2(float(b.x) * C + C * 0.5, float(b.y) * C + C * 0.5)
					_dash_line(p1, p2, Color(1, 1, 1, 0.65), 4.0, 9.0, -pulse * 30.0)

	# ghost preview
	if show_ghost:
		_draw_ghost()

	# particles
	for p: Dictionary in particles:
		var pc: Color = p["col"]
		draw_circle(Vector2(float(p["x"]), float(p["y"])), float(p["size"]),
				Color(pc.r, pc.g, pc.b, float(p["a"])))

	draw_set_transform(Vector2.ZERO)


func _tile_rect(c: int, r: int, yoff: float) -> Rect2:
	var s := C - 12.0
	return Rect2(float(c) * C + 6.0, float(r) * C + 6.0 + yoff, s, s)


func _draw_tile_glow(c: int, r: int, who: int, yoff: float, is_win: bool) -> void:
	if no_glow and not is_win:
		return
	var rect := _tile_rect(c, r, yoff)
	var infl := rect.size.x * float(Art.GPAD) / float(Art.TEX)
	var gtex: Texture2D
	var mod := Color(1, 1, 1, 1)
	if is_win:
		gtex = Art.glowc(Color(1, 1, 1, 0.85))
		mod = Color(1, 1, 1, clampf(0.55 + 0.25 * sin(pulse * 6.0), 0.0, 1.0))
	else:
		gtex = Art.glow(who)
	draw_texture_rect(gtex, Rect2(rect.position - Vector2(infl, infl),
			rect.size + Vector2(infl, infl) * 2.0), false, mod)


func _draw_tile_face(c: int, r: int, who: int, yoff: float, is_win: bool) -> void:
	var rect := _tile_rect(c, r, yoff)
	# opaque base first: keeps the tile readable even if a driver mishandles the
	# scaled texture, and gives the rounded corners a solid backing.
	draw_style_box(_sb(Art.tile_base(who), 13.5), rect)
	draw_texture_rect(Art.tile(who, is_win), rect, false)


func _draw_ghost() -> void:
	if engine == null:
		return
	var s := sel_shape
	var o := sel_orient
	if s < 0 or s >= LinkxEngine.ors.size():
		return
	var cells: Array = LinkxEngine.ors[s][o]
	var who := engine.turn + 1
	var gc := LK.player_main(who)
	var r := engine.fit(s, o, sel_col)
	if r >= 0:
		for d: Vector2i in cells:
			var rect := Rect2(float(sel_col + d.x) * C + 7.5,
					float(r + d.y) * C + 7.5, C - 15.0, C - 15.0)
			var a := 0.18 + sin(pulse * 4.0) * 0.06
			draw_style_box(_sb(Color(gc.r, gc.g, gc.b, a), 12.0), rect)
			_dash_rrect(rect, 12.0, Color(gc.r, gc.g, gc.b, 0.85), 3.0, 7.5, pulse * 30.0)
	else:
		var bad := Color(0.972549, 0.443137, 0.443137, 1.0)
		for d: Vector2i in cells:
			var c := sel_col + d.x
			if c < 0 or c > 8:
				continue
			var rect := Rect2(float(c) * C + 9.0, float(d.y) * C + 9.0, C - 18.0, C - 18.0)
			draw_style_box(_sb(Color(bad.r, bad.g, bad.b, 0.15), 12.0), rect)
			var b := _sb(Color(0, 0, 0, 0), 12.0)
			b.draw_center = false
			b.set_border_width_all(2)
			b.border_color = Color(bad.r, bad.g, bad.b, 0.65)
			draw_style_box(b, rect)


# ------------------------------------------------------------------ dash helpers
func _dash_line(a: Vector2, b: Vector2, col: Color, w: float, dash: float, offset: float) -> void:
	var length := a.distance_to(b)
	if length <= 0.01:
		return
	var dir := (b - a) / length
	var t := -fposmod(offset, dash * 2.0)
	while t < length:
		var s0 := maxf(t, 0.0)
		var e0 := minf(t + dash, length)
		if e0 > s0:
			draw_line(a + dir * s0, a + dir * e0, col, w, true)
		t += dash * 2.0


func _rrect_path(rect: Rect2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var corners := [
		[Vector2(rect.position.x + r, rect.position.y + r), PI],
		[Vector2(rect.end.x - r, rect.position.y + r), PI * 1.5],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5],
	]
	var steps := 6
	for corner: Array in corners:
		var center: Vector2 = corner[0]
		var start: float = corner[1]
		for i in range(steps + 1):
			var ang := start + (PI * 0.5) * float(i) / float(steps)
			pts.append(center + Vector2(cos(ang), sin(ang)) * r)
	return pts


func _dash_rrect(rect: Rect2, radius: float, col: Color, w: float, dash: float, offset: float) -> void:
	var pts := _rrect_path(rect, radius)
	var acc := 0.0
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		_dash_line(a, b, col, w, dash, offset + acc)
		acc += a.distance_to(b)


# ------------------------------------------------------------------- input
func _col_at(pos: Vector2) -> int:
	if pos.y < 0.0 or pos.y > B:
		return -1
	return clampi(int(floor(pos.x / C)), 0, 8)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var c := _col_at(event.position)
		if c >= 0 and c != sel_col:
			column_changed.emit(c)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var c := _col_at(event.position)
			if c >= 0 and c != sel_col and show_ghost:
				column_changed.emit(c)
			else:
				drop_requested.emit()
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			rotate_requested.emit()
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP
				or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			rotate_requested.emit()
	elif event is InputEventScreenTouch and event.pressed:
		var c := _col_at(event.position)
		if c < 0:
			return
		if c == sel_col:
			drop_requested.emit()
		else:
			column_changed.emit(c)
