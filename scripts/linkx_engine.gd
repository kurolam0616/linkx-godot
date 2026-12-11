class_name LinkxEngine
extends RefCounted

## LINKX rule engine — faithful port of the reference implementation.
##
## Gravity support rule: a piece lands in column `a` at row `r` when every cell
## of its bottom profile sits on top of the column stack, so the drop row comes
## from the single equation  h[c] + bottom(c) == K  for all touched columns.
## Win condition: an 8-connected group touching two opposite borders.

const NCOL := 9
const NROW := 9
const NCELL := 81

const SHAPES: Array = [
	[Vector2i(0, 0)],
	[Vector2i(0, 0), Vector2i(1, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)],
	[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)],
]

## ors[s] -> Array of normalized cell arrays (rotations + mirrored rotations, deduped)
static var ors: Array = []
## pro[s][o] -> { minx, maxx, flat: Array[Vector2i(column offset, bottom row)] }
static var pro: Array = []


static func _static_init() -> void:
	_build_tables()


static func _norm(cells: Array) -> Array:
	var mx := 99
	var my := 99
	for c: Vector2i in cells:
		mx = mini(mx, c.x)
		my = mini(my, c.y)
	var out: Array = []
	for c: Vector2i in cells:
		out.append(Vector2i(c.x - mx, c.y - my))
	return out


static func _rot(cells: Array) -> Array:
	var out: Array = []
	for c: Vector2i in cells:
		out.append(Vector2i(-c.y, c.x))
	return out


static func _mir(cells: Array) -> Array:
	var out: Array = []
	for c: Vector2i in cells:
		out.append(Vector2i(-c.x, c.y))
	return out


static func _key(cells: Array) -> String:
	var arr: Array = cells.duplicate()
	arr.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x == b.x:
			return a.y < b.y
		return a.x < b.x)
	var parts := PackedStringArray()
	for c: Vector2i in arr:
		parts.append("%d,%d" % [c.x, c.y])
	return ";".join(parts)


static func _build_tables() -> void:
	ors = []
	pro = []
	for s in range(SHAPES.size()):
		var seen := {}
		var list: Array = []
		var cur: Array = SHAPES[s]
		for _pass in range(2):
			for _k in range(4):
				var n := _norm(cur)
				var key := _key(n)
				if not seen.has(key):
					seen[key] = true
					list.append(n)
				cur = _rot(cur)
			cur = _mir(SHAPES[s])
		ors.append(list)

		var plist: Array = []
		for oi in range(list.size()):
			var cells: Array = list[oi]
			var cols := {}
			var mx := 99
			var xx := -99
			for c: Vector2i in cells:
				mx = mini(mx, c.x)
				xx = maxi(xx, c.x)
				if not cols.has(c.x) or c.y > int(cols[c.x]):
					cols[c.x] = c.y
			var flat: Array = []
			for x in range(mx, xx + 1):
				flat.append(Vector2i(x, int(cols[x])))
			plist.append({"minx": mx, "maxx": xx, "flat": flat})
		pro.append(plist)


# ---------------------------------------------------------------- instance state
var bd: PackedByteArray = PackedByteArray()
var h: PackedInt32Array = PackedInt32Array()
var inv: Array = []
var turn := 0


func _init() -> void:
	reset()


func reset() -> void:
	bd = PackedByteArray()
	bd.resize(NCELL)
	bd.fill(0)
	h = PackedInt32Array()
	h.resize(NCOL)
	h.fill(0)
	inv = [[2, 2, 2, 2, 2, 2, 2], [2, 2, 2, 2, 2, 2, 2]]
	turn = 0


func get_cell(c: int, r: int) -> int:
	if c < 0 or c > 8 or r < 0 or r > 8:
		return -1
	return int(bd[r * NCOL + c])


func set_cell(c: int, r: int, v: int) -> void:
	bd[r * NCOL + c] = v


## Returns the landing row for shape `s`, orientation `o` anchored at column `a`,
## or -1 when the placement is illegal.
func fit(s: int, o: int, a: int) -> int:
	var p: Dictionary = pro[s][o]
	if a + int(p.minx) < 0 or a + int(p.maxx) > 8:
		return -1
	var K := -1
	for f: Vector2i in p.flat:
		var k: int = int(h[a + f.x]) + f.y
		if K < 0:
			K = k
		elif k != K:
			return -1
	if K > 8:
		return -1
	return 8 - K


func place(s: int, o: int, a: int, r: int, who: int) -> void:
	for d: Vector2i in ors[s][o]:
		var c := a + d.x
		var y := r + d.y
		set_cell(c, y, who)
		h[c] += 1
	inv[who - 1][s] -= 1


func unplace(s: int, o: int, a: int, r: int, who: int) -> void:
	for d: Vector2i in ors[s][o]:
		var c := a + d.x
		var y := r + d.y
		set_cell(c, y, 0)
		h[c] -= 1
	inv[who - 1][s] += 1


func has_move(who: int) -> bool:
	var invs: Array = inv[who - 1]
	for s in range(SHAPES.size()):
		if int(invs[s]) > 0:
			var orients: Array = ors[s]
			for o in range(orients.size()):
				for a in range(NCOL):
					if fit(s, o, a) >= 0:
						return true
	return false


@warning_ignore("integer_division")
func groups(who: int) -> Array:
	var seen := PackedByteArray()
	seen.resize(NCELL)
	seen.fill(0)
	var out: Array = []
	for i in range(NCELL):
		if int(bd[i]) == who and seen[i] == 0:
			var stack := PackedInt32Array()
			stack.append(i)
			var g := PackedInt32Array()
			seen[i] = 1
			while stack.size() > 0:
				var idx: int = stack[stack.size() - 1]
				stack.remove_at(stack.size() - 1)
				g.append(idx)
				var r: int = idx / NCOL
				var c: int = idx % NCOL
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nr := r + dy
						var nc := c + dx
						if nr >= 0 and nr < NROW and nc >= 0 and nc < NCOL:
							var j: int = nr * NCOL + nc
							if int(bd[j]) == who and seen[j] == 0:
								seen[j] = 1
								stack.append(j)
			out.append(g)
	return out


@warning_ignore("integer_division")
func big_group(who: int) -> int:
	var best := 0
	for g: PackedInt32Array in groups(who):
		if g.size() > best:
			best = g.size()
	return best


@warning_ignore("integer_division")
func check_wins(who: int) -> Dictionary:
	for g: PackedInt32Array in groups(who):
		var l := 9
		var r := -1
		var t := 9
		var b := -1
		for idx: int in g:
			var row: int = idx / NCOL
			var c: int = idx % NCOL
			if c < l:
				l = c
			if c > r:
				r = c
			if row < t:
				t = row
			if row > b:
				b = row
		if l == 0 and r == 8:
			return {"axis": "lr", "group": g}
		if t == 0 and b == 8:
			return {"axis": "tb", "group": g}
	return {}


func all_moves(who: int) -> Array:
	var out: Array = []
	var invs: Array = inv[who - 1]
	for s in range(SHAPES.size()):
		if int(invs[s]) <= 0:
			continue
		var orients: Array = ors[s]
		for o in range(orients.size()):
			for a in range(NCOL):
				var r := fit(s, o, a)
				if r >= 0:
					out.append({"s": s, "o": o, "a": a, "r": r})
	return out


## Every immediate winning move, tagged with the keys of the cells it fills.
func winning_moves(who: int) -> Array:
	var out: Array = []
	var invs: Array = inv[who - 1]
	for s in range(SHAPES.size()):
		if int(invs[s]) <= 0:
			continue
		var orients: Array = ors[s]
		for o in range(orients.size()):
			var cells: Array = orients[o]
			var minx := 99
			var maxx := -99
			var miny := 99
			for c: Vector2i in cells:
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
			for a in range(NCOL):
				var r := fit(s, o, a)
				if r < 0:
					continue
				var maybe_tb := (r + miny == 0)
				var maybe_lr := (a + minx == 0 and a + maxx == 8)
				if not (maybe_tb or maybe_lr):
					continue
				place(s, o, a, r, who)
				var w := check_wins(who)
				unplace(s, o, a, r, who)
				if not w.is_empty():
					var keys: Array = []
					for c: Vector2i in cells:
						keys.append((a + c.x) * 10 + (r + c.y))
					out.append({"s": s, "o": o, "a": a, "r": r, "keys": keys})
	return out


func occupancy() -> int:
	var n := 0
	for i in range(NCELL):
		if int(bd[i]) != 0:
			n += 1
	return n
